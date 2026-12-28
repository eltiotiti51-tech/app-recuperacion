//! Pide a Apple el permiso para instalar la app en el reloj, y la firma.
#![allow(deprecated)]

use std::path::Path;

use apple_codesign_quick::{BundleSigningSettings, ProvisioningProfile, RustCryptoCmsSigner, sign_bundle};
use isideload::{
    anisette::remote_v3::RemoteV3AnisetteProvider,
    auth::apple_account::{AppleAccount, TwoFactorCallbackParams, TwoFactorCallbackResponse},
    dev::{
        app_ids::{AppId, ListAppIdsResponse, Profile},
        certificates::CertificatesApi,
        developer_session::DeveloperSession,
        device_type::{DeveloperDeviceType, dev_url},
        devices::DeveloperDevice,
        teams::{DeveloperTeam, TeamsApi},
    },
    sideload::{builder::MaxCertsBehavior, cert_identity::CertificateIdentity},
    util::{callbacks::MaxCertsCallbackBox, keyring_storage::KeyringStorage},
};
use plist::{Dictionary, Value};
use rootcause::prelude::*;
use tracing::info;

use crate::preguntar;

const PROGRAMA: &str = "zenit-reloj";
/// Permiso de Salud en el catálogo de Apple.
const SALUD: &str = "HK421J6T7P";

fn guardado() -> Box<KeyringStorage> {
    Box::new(KeyringStorage::new(PROGRAMA.into()))
}

pub struct Cuenta {
    sesion: DeveloperSession,
    equipo: DeveloperTeam,
    correo: String,
}

async fn codigo(p: TwoFactorCallbackParams) -> Result<TwoFactorCallbackResponse, Report> {
    if let Some(e) = &p.last_error {
        println!("   Apple dice: {e}");
    }
    loop {
        let r = preguntar("   Código de 6 números (o S para recibirlo por SMS): ")?;
        let r = r.replace([' ', '-'], "");
        if r.len() == 6 && r.chars().all(|c| c.is_ascii_digit()) {
            return Ok(TwoFactorCallbackResponse::SubmitCode(r));
        }
        if r.eq_ignore_ascii_case("s") {
            match p.numbers.as_slice() {
                [] => println!("   Apple no ofrece SMS para esta cuenta."),
                n => {
                    let elegido = p.selected_number_id.unwrap_or(n[0].id);
                    return Ok(TwoFactorCallbackResponse::SendSms(elegido));
                }
            }
        }
    }
}

impl Cuenta {
    pub async fn entrar(correo: &str, clave: &str) -> Result<Self, Report> {
        let correo = correo.trim().to_lowercase();
        let mut cuenta = AppleAccount::builder(&correo)
            .anisette_provider(RemoteV3AnisetteProvider::default_provider()?.set_storage(guardado()))
            .login(clave, codigo)
            .await
            .context("Apple no aceptó el inicio de sesión")?;
        let mut sesion = DeveloperSession::from_account(&mut cuenta).await?;
        let equipo = sesion
            .list_teams()
            .await?
            .into_iter()
            .next()
            .ok_or_else(|| report!("La cuenta no tiene un equipo personal de Apple"))?;

        // Nunca se anula el certificado de otro programa: eso dejaría de abrir sus apps.
        let ajenos: Vec<_> = sesion
            .list_all_development_certs(&equipo, DeveloperDeviceType::Ios)
            .await?
            .into_iter()
            .filter(|c| c.serial_number.is_some() && c.machine_name.as_deref() != Some(PROGRAMA))
            .map(|c| c.machine_name.unwrap_or_else(|| "otro programa".into()))
            .collect();
        if !ajenos.is_empty() {
            bail!(
                "Esta cuenta ya la usa {} para firmar apps. Para no arruinar esas apps no sigo: usa la cuenta de Apple que hiciste solo para el reloj.",
                ajenos.join(", ")
            );
        }
        Ok(Self { sesion, equipo, correo })
    }

    /// Los pedidos para el reloj van por la ruta de iOS con esta marca.
    async fn pedir<T: serde::de::DeserializeOwned>(
        &mut self,
        accion: &str,
        campos: &[(&str, Value)],
        respuesta: &str,
    ) -> Result<T, Report> {
        let mut cuerpo = Dictionary::new();
        cuerpo.insert("teamId".into(), self.equipo.team_id.clone().into());
        cuerpo.insert("DTDK_Platform".into(), "watchos".into());
        for (k, v) in campos {
            cuerpo.insert((*k).into(), v.clone());
        }
        self.sesion.send_dev_request(&dev_url(accion, DeveloperDeviceType::Ios), cuerpo, respuesta).await
    }

    async fn registrar(&mut self, udid: &str, nombre: &str) -> Result<(), Report> {
        let ya: Vec<DeveloperDevice> = self.pedir("listDevices", &[], "devices").await?;
        if ya.iter().any(|d| d.device_number.eq_ignore_ascii_case(udid)) {
            return Ok(());
        }
        let limpio: String = nombre.chars().filter(|c| c.is_ascii_alphanumeric() || *c == ' ').collect();
        let limpio = if limpio.trim().is_empty() { "Apple Watch".to_string() } else { limpio };
        let _: DeveloperDevice = self
            .pedir("addDevice", &[("name", limpio.into()), ("deviceNumber", udid.into())], "device")
            .await
            .context("Apple no dejó registrar el reloj en la cuenta")?;
        Ok(())
    }

    async fn permiso(&mut self, id: &str, udid: &str) -> Result<Profile, Report> {
        let todos: Dictionary = {
            let mut cuerpo = Dictionary::new();
            cuerpo.insert("teamId".into(), self.equipo.team_id.clone().into());
            cuerpo.insert("DTDK_Platform".into(), "watchos".into());
            self.sesion
                .send_dev_request_no_response(&dev_url("listAppIds", DeveloperDeviceType::Ios), cuerpo)
                .await?
        };
        let todos: ListAppIdsResponse = plist::from_value(&Value::Dictionary(todos))?;
        let app = match todos.app_ids.into_iter().find(|a| a.identifier == id) {
            Some(a) => a,
            None => {
                self.pedir::<AppId>("addAppId", &[("name", "ZenitReloj".into()), ("identifier", id.into())], "appId")
                    .await
                    .context("Apple no dejó registrar la app")?
            }
        };
        if app.features.get(SALUD).and_then(Value::as_boolean) != Some(true) {
            self.pedir::<AppId>(
                "updateAppId",
                &[("appIdId", app.app_id_id.clone().into()), (SALUD, true.into())],
                "appId",
            )
            .await
            .context("Apple no activó el permiso de Salud")?;
        }
        let perfil: Profile = self
            .pedir(
                "downloadTeamProvisioningProfile",
                &[("appIdId", app.app_id_id.into())],
                "provisioningProfile",
            )
            .await
            .context("Apple no entregó el permiso para instalar")?;
        revisar(&ProvisioningProfile::parse(perfil.encoded_profile.as_ref())?, id, udid)?;
        Ok(perfil)
    }

    pub async fn firmar(&mut self, app: &Path, udid: &str, nombre: &str) -> Result<String, Report> {
        println!("   Registro el reloj en la cuenta…");
        self.registrar(udid, nombre).await?;
        println!("   Pido el certificado…");
        let sin_anular: MaxCertsBehavior<MaxCertsCallbackBox> = MaxCertsBehavior::Error;
        let identidad = CertificateIdentity::retrieve(
            PROGRAMA,
            &self.correo,
            &mut self.sesion,
            &self.equipo,
            guardado().as_ref(),
            &sin_anular,
        )
        .await
        .context("Apple no entregó el certificado")?;
        // Con el equipo al final, para no chocar con el que registró Xcode.
        let id = format!("{}.{}", crate::ID, self.equipo.team_id);
        println!("   Pido el permiso de Salud…");
        let perfil = self.permiso(&id, udid).await?;
        let datos: &[u8] = perfil.encoded_profile.as_ref();
        let leido = ProvisioningProfile::parse(datos)?;
        let cadena = identidad.profile_to_certificate_chain(&leido)?;
        let firmante = RustCryptoCmsSigner::new(identidad.private_key, identidad.certificate, cadena);
        println!("   Firmo la app…");
        firmar_app(app, &id, &self.equipo.team_id, datos, &leido, &firmante)?;
        let vence = perfil.date_expire.to_xml_format();
        info!("Perfil hasta {vence}");
        Ok(vence)
    }
}

pub fn firmar_app(
    app: &Path,
    id: &str,
    equipo: &str,
    perfil: &[u8],
    leido: &ProvisioningProfile,
    firmante: &RustCryptoCmsSigner,
) -> Result<(), Report> {
    let ruta = app.join("Info.plist");
    let mut info: Dictionary = plist::from_file(&ruta)?;
    info.insert("CFBundleIdentifier".into(), id.into());
    Value::Dictionary(info).to_file_binary(&ruta)?;
    let mut ajustes = BundleSigningSettings::new(equipo, leido.entitlements().clone(), Some(firmante));
    ajustes.embedded_mobileprovision = Some(perfil);
    sign_bundle(app, &ajustes)?;
    Ok(())
}

/// Mejor detenerse aquí con un motivo claro que dejar que el reloj rechace la app.
pub fn revisar(p: &ProvisioningProfile, id: &str, udid: &str) -> Result<(), Report> {
    if p.entitlements().get("com.apple.developer.healthkit").and_then(Value::as_boolean) != Some(true) {
        bail!("El permiso de Apple llegó sin Salud. Espera un minuto y prueba de nuevo.");
    }
    let mio = p.entitlements().get("application-identifier").and_then(Value::as_string).unwrap_or("");
    if !mio.ends_with(id) {
        bail!("El permiso de Apple es para otra app ({mio})");
    }
    let relojes = p.plist().get("ProvisionedDevices").and_then(Value::as_array);
    if !relojes.is_some_and(|v| v.iter().any(|x| x.as_string().is_some_and(|s| s.eq_ignore_ascii_case(udid)))) {
        bail!("El permiso de Apple llegó sin tu reloj en la lista. Espera un minuto y prueba de nuevo.");
    }
    Ok(())
}
