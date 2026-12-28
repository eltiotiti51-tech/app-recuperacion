//! Habla con el Apple Watch a través del iPhone conectado por cable.
//!
//! El envío de la app está adaptado de `watch_install.rs` de iloader (AndreySemjonov)
//! e isideload (nab138), ambos con licencia MIT.

use std::{
    path::{Path, PathBuf},
    time::{Duration, Instant},
};

use idevice::{
    Idevice, IdeviceError, IdeviceService,
    pairing_file::PairingFile,
    provider::{IdeviceProvider, UsbmuxdProvider},
    services::{companion_proxy::CompanionProxy, lockdown::LockdownClient},
    usbmuxd::{Connection, UsbmuxdAddr, UsbmuxdConnection},
};
use plist::{Dictionary, Value};
use rootcause::prelude::*;
use tokio::time::{sleep, timeout};
use tracing::{info, warn};

const PUERTO: u16 = 62078;
const LOCKDOWN: &str = "com.apple.mobile.lockdownd";
const ENVIO: &str = "com.apple.streaming_zip_conduit";
const ESPERA: Duration = Duration::from_secs(20);
const SIN_RESPUESTA: Duration = Duration::from_secs(180);

pub struct Reloj {
    pub udid: String,
    pub nombre: String,
    pub modelo: String,
    pub version: String,
}

pub struct Enlace {
    lockdown: LockdownClient,
    pareja: PairingFile,
    legado: bool,
}

/// Todo lo que puede quedarse esperando a un aparato lleva un límite.
async fn limite<T>(
    que: &str,
    tiempo: Duration,
    f: impl Future<Output = Result<T, IdeviceError>>,
) -> Result<T, Report> {
    match timeout(tiempo, f).await {
        Ok(Ok(v)) => Ok(v),
        Ok(Err(e)) => Err(report!("{que}: {e:?}")),
        Err(_) => Err(report!("{que}: no respondió en {} segundos", tiempo.as_secs())),
    }
}

pub async fn iphone() -> Result<UsbmuxdProvider, Report> {
    let dir = UsbmuxdAddr::default();
    let mut mux = limite("Servicio de Apple del computador", ESPERA, UsbmuxdConnection::default())
        .await
        .context("No pude hablar con el programa de Apple de este computador. Abre iTunes o la app Dispositivos Apple y prueba de nuevo.")?;
    let todos = limite("Lista de aparatos", ESPERA, mux.get_devices()).await?;
    let usb: Vec<_> = todos
        .into_iter()
        .filter(|d| matches!(d.connection_type, Connection::Usb))
        .collect();
    match usb.len() {
        0 => bail!("No veo ningún iPhone por cable. Conéctalo, desbloquéalo y toca Confiar si pregunta."),
        1 => Ok(usb[0].to_provider(dir, "zenit-reloj")),
        _ => bail!("Hay más de un iPhone o iPad conectado. Deja solo el que está enlazado con el reloj."),
    }
}

async fn compania(p: &UsbmuxdProvider) -> Result<CompanionProxy, Report> {
    limite("Puente hacia el reloj", ESPERA, CompanionProxy::connect(p))
        .await
        .context("El iPhone no abrió el puente hacia el reloj. Revisa que esté desbloqueado y que confíe en este computador.")
        .map_err(Report::into_dynamic)
}

pub async fn buscar(p: &UsbmuxdProvider) -> Result<Reloj, Report> {
    let mut c = compania(p).await?;
    let lista = limite("Relojes enlazados", ESPERA, c.get_device_registry()).await.context(
        "Este iPhone no tiene un Apple Watch enlazado, o no lo está viendo ahora. Usa el iPhone con el que está enlazado y enciende su Bluetooth.",
    )?;
    let udid = match lista.as_slice() {
        [] => bail!("Este iPhone no tiene un Apple Watch enlazado. Tiene que ser el iPhone que usa el reloj."),
        [uno] => uno.clone(),
        _ => bail!("Hay más de un Apple Watch enlazado con este iPhone y no sé cuál elegir."),
    };
    let mut dato = async |clave: &str| -> String {
        match timeout(ESPERA, c.get_value(udid.as_str(), clave)).await {
            Ok(Ok(Value::String(s))) => s,
            otro => {
                warn!("El iPhone no dio {clave}: {otro:?}");
                "?".into()
            }
        }
    };
    let nombre = dato("DeviceName").await;
    let modelo = dato("ProductType").await;
    let version = dato("ProductVersion").await;
    Ok(Reloj { udid, nombre, modelo, version })
}

async fn abrir_puerto(p: &UsbmuxdProvider, puerto: u16, servicio: &str) -> Result<Idevice, Report> {
    let local = limite(
        "Abrir el puente",
        ESPERA,
        compania(p).await?.start_forwarding_service_port(puerto, Some(servicio), None),
    )
    .await?;
    let mut ultimo = String::new();
    for _ in 0..20 {
        match timeout(ESPERA, p.connect(local)).await {
            Ok(Ok(c)) => return Ok(c),
            Ok(Err(e)) => ultimo = format!("{e:?}"),
            Err(_) => ultimo = "sin respuesta".into(),
        }
        sleep(Duration::from_millis(100)).await;
    }
    bail!("El reloj no contestó por el iPhone ({ultimo})")
}

async fn cerrar_puerto(p: &UsbmuxdProvider, puerto: u16) {
    if let Ok(mut c) = compania(p).await
        && let Err(e) = limite("Cerrar el puente", ESPERA, c.stop_forwarding_service_port(puerto)).await
    {
        warn!("{e}");
    }
}

pub async fn terminar(p: &UsbmuxdProvider) {
    cerrar_puerto(p, PUERTO).await;
}

/// Pide permiso al reloj hasta que responde. El puente por el iPhone se corta a
/// menudo mientras la pregunta está en pantalla, así que se reconecta solo.
pub async fn emparejar(
    mut abrir: impl AsyncFnMut() -> Result<Idevice, Report>,
    mut host: String,
    buid: &str,
    tiempo: Duration,
    pausa: Duration,
) -> Result<(LockdownClient, PairingFile), Report> {
    let fin = Instant::now() + tiempo;
    let mut conexion: Option<LockdownClient> = None;
    let (mut pregunto, mut bloqueado, mut otro_nombre) = (false, false, false);
    let mut cortes = 0;
    let mut ultimo = String::from("sin respuesta");
    while Instant::now() < fin {
        let mut reloj = match conexion.take() {
            Some(c) => c,
            None => match abrir().await {
                Ok(c) => LockdownClient::new(c),
                Err(e) => {
                    warn!("No se abrió el puente: {e}");
                    ultimo = e.to_string();
                    cortes += 1;
                    if cortes == 1 {
                        println!("   Se cortó la conexión con el reloj. Sigo intentando…");
                    }
                    sleep(pausa).await;
                    continue;
                }
            },
        };
        match timeout(ESPERA, reloj.pair_once(host.clone(), buid, Some("Zenit"))).await {
            Ok(Ok(pareja)) => {
                println!("   El reloj confía en este computador.");
                return Ok((reloj, pareja));
            }
            Ok(Err(IdeviceError::PairingDialogResponsePending)) => {
                if !pregunto {
                    println!("   >>> EL RELOJ ESTÁ PREGUNTANDO AHORA. Toca Confiar en su pantalla. <<<");
                }
                pregunto = true;
                conexion = Some(reloj);
            }
            Ok(Err(IdeviceError::PasswordProtected)) => {
                if !bloqueado {
                    println!("   El reloj está bloqueado. Escribe su código, te espero…");
                }
                bloqueado = true;
                conexion = Some(reloj);
            }
            Ok(Err(IdeviceError::UserDeniedPairing)) => {
                info!("El reloj respondió No confiar (preguntó: {pregunto}, otro nombre: {otro_nombre})");
                if pregunto {
                    bail!("El reloj respondió No confiar. Prueba de nuevo y toca Confiar.");
                }
                if otro_nombre {
                    bail!("El reloj rechaza la conexión sin preguntar, también como computador nuevo.");
                }
                println!("   El reloj rechazó sin preguntar. Me presento como un computador nuevo…");
                otro_nombre = true;
                host = uuid::Uuid::new_v4().to_string().to_uppercase();
            }
            Ok(Err(IdeviceError::Socket(e))) => {
                warn!("Corte: {e}");
                ultimo = format!("se cortó la conexión ({e})");
                cortes += 1;
                if cortes == 1 {
                    println!("   Se cortó la conexión con el reloj. Sigo intentando…");
                }
            }
            Ok(Err(e)) => bail!("El reloj no aceptó la conexión: {e:?}"),
            Err(_) => {
                warn!("Sin respuesta al pedir permiso");
                cortes += 1;
            }
        }
        sleep(pausa).await;
    }
    if pregunto {
        bail!("El reloj preguntó, pero nadie tocó Confiar a tiempo.");
    }
    if bloqueado {
        bail!("El reloj siguió bloqueado. Póntelo, escribe su código y prueba de nuevo.");
    }
    bail!("El reloj no alcanzó a responder. Cortes: {cortes}. Último: {ultimo}")
}

/// Abre la sesión segura con el reloj. La primera vez el reloj pregunta si confía.
pub async fn enlazar(p: &UsbmuxdProvider) -> Result<Enlace, Report> {
    let del_iphone = limite("Permiso del iPhone", ESPERA, p.get_pairing_file()).await?;
    let (mut lockdown, pareja) = emparejar(
        async || abrir_puerto(p, PUERTO, LOCKDOWN).await,
        del_iphone.host_id.clone(),
        &del_iphone.system_buid,
        Duration::from_secs(240),
        Duration::from_secs(2),
    )
    .await?;
    for intento in 1.. {
        match limite("Sesión con el reloj", ESPERA, lockdown.start_session(&pareja)).await {
            Ok(legado) => return Ok(Enlace { lockdown, pareja, legado }),
            Err(e) if intento < 5 => {
                warn!("{e} (intento {intento})");
                sleep(Duration::from_secs(2)).await;
                lockdown = LockdownClient::new(abrir_puerto(p, PUERTO, LOCKDOWN).await?);
            }
            Err(e) => return Err(e),
        }
    }
    unreachable!()
}

impl Enlace {
    pub async fn dato(&mut self, clave: &str) -> String {
        match timeout(ESPERA, self.lockdown.get_value(Some(clave), None)).await {
            Ok(Ok(Value::String(s))) => s,
            _ => "?".into(),
        }
    }

    /// Pregunta si el reloj ofrece el servicio que recibe apps, sin mandar nada.
    pub async fn acepta_apps(&mut self) -> Result<(), Report> {
        limite("Servicio que recibe apps", ESPERA, self.lockdown.start_service(ENVIO)).await?;
        Ok(())
    }

    pub async fn instalar(&mut self, p: &UsbmuxdProvider, app: &Path, avance: impl Fn(u64)) -> Result<(), Report> {
        let mut pausa = 400;
        for intento in 1.. {
            match self.enviar(p, app, &avance).await {
                Err(e) if intento < 7 && ocupado(&e) => {
                    warn!("El reloj todavía está ocupado con otra instalación (intento {intento})");
                    sleep(Duration::from_millis(pausa)).await;
                    pausa = (pausa * 2).min(2500);
                }
                otro => return otro,
            }
        }
        unreachable!()
    }

    async fn enviar(&mut self, p: &UsbmuxdProvider, app: &Path, avance: &impl Fn(u64)) -> Result<(), Report> {
        let (puerto, ssl) =
            limite("Servicio que recibe apps", ESPERA, self.lockdown.start_service(ENVIO)).await?;
        let r = async {
            let mut c = abrir_puerto(p, puerto, ENVIO).await?;
            if ssl {
                limite("Conexión segura para enviar", ESPERA, c.start_session(&self.pareja, self.legado)).await?;
            }
            transmitir(&mut c, app, avance).await
        }
        .await;
        cerrar_puerto(p, puerto).await;
        r
    }
}

fn ocupado(e: &Report) -> bool {
    let m = format!("{e:?}");
    m.contains("IXErrorDomain Code=48") || m.contains("A coordinated install exists for this identity")
}

async fn crudo(c: &mut Idevice, d: &[u8]) -> Result<(), Report> {
    limite("Envío al reloj", SIN_RESPUESTA, c.send_raw(d)).await
}

pub async fn transmitir(c: &mut Idevice, app: &Path, avance: &impl Fn(u64)) -> Result<(), Report> {
    let nombre = app.file_name().and_then(|n| n.to_str()).ok_or_else(|| report!("La app no tiene nombre"))?;
    let mut rutas = Vec::new();
    juntar(app, &mut rutas)?;
    rutas.sort();

    let mut archivos = Vec::new();
    let mut total = 0u64;
    for r in rutas {
        let rel = r.strip_prefix(app)?.to_string_lossy().replace('\\', "/");
        let datos = std::fs::read(&r)?;
        total += datos.len() as u64;
        archivos.push((format!("Payload/{nombre}/{rel}"), datos));
    }
    info!("Mando {} archivos, {} KB", archivos.len(), total / 1024);

    let mut opciones = Dictionary::new();
    opciones.insert("DisableDeltaTransfer".into(), 1.into());
    opciones.insert("InstallDeltaTypeKey".into(), "InstallDeltaTypeSparseIPAFiles".into());
    opciones.insert("IsUserInitiated".into(), 1.into());
    opciones.insert("PackageType".into(), "Customer".into());
    opciones.insert("PreferWifi".into(), 1.into());
    let mut inicio = Dictionary::new();
    inicio.insert("InstallOptionsDictionary".into(), Value::Dictionary(opciones));
    inicio.insert("InstallTransferredDirectory".into(), 1.into());
    inicio.insert("MediaSubdir".into(), format!("PublicStaging/{nombre}.ipa").into());
    inicio.insert("UserInitiatedTransfer".into(), 0.into());
    let mut b = Vec::new();
    Value::Dictionary(inicio).to_writer_xml(&mut b)?;
    let mut marco = (b.len() as u32).to_be_bytes().to_vec();
    marco.extend(b);
    crudo(c, &marco).await?;

    let mut meta = Dictionary::new();
    meta.insert("StandardDirectoryPerms".into(), 16877.into());
    meta.insert("StandardFilePerms".into(), (-32348).into());
    meta.insert("RecordCount".into(), (archivos.len() as i64 + 2).into());
    meta.insert("TotalUncompressedBytes".into(), (total as i64).into());
    meta.insert("Version".into(), 2.into());
    let mut b = Vec::new();
    Value::Dictionary(meta).to_writer_xml(&mut b)?;
    crudo(c, &cabecera("META-INF/", &[])?).await?;
    for (n, d) in std::iter::once(("META-INF/com.apple.ZipMetadata.plist".to_string(), b)).chain(archivos) {
        crudo(c, &cabecera(&n, &d)?).await?;
        crudo(c, &d).await?;
    }
    crudo(c, &[0x50, 0x4b, 0x01, 0x02]).await?;

    loop {
        let r = leer(c).await?;
        if r.get("Status").and_then(Value::as_string) == Some("DataComplete") {
            avance(100);
            return Ok(());
        }
        let Some(x) = r.get("InstallProgressDict").and_then(Value::as_dictionary) else {
            bail!("Respuesta inesperada del reloj: {r:?}");
        };
        if let Some(e) = x.get("Error").and_then(Value::as_string) {
            let d = x.get("ErrorDescription").and_then(Value::as_string).unwrap_or("sin detalle");
            bail!("El reloj rechazó la app: {e}: {d}");
        }
        let n = x.get("PercentComplete").and_then(Value::as_unsigned_integer).unwrap_or(0);
        let estado = x.get("Status").and_then(Value::as_string).unwrap_or("");
        info!("{n} % {estado}");
        avance(n);
    }
}

async fn leer(c: &mut Idevice) -> Result<Dictionary, Report> {
    let l = limite("Respuesta del reloj", SIN_RESPUESTA, c.read_raw(4)).await?;
    let n = u32::from_be_bytes([l[0], l[1], l[2], l[3]]) as usize;
    if n > 4 << 20 {
        bail!("Respuesta del reloj demasiado larga ({n})");
    }
    let d = limite("Respuesta del reloj", SIN_RESPUESTA, c.read_raw(n)).await?;
    Ok(plist::from_bytes(&d)?)
}

fn juntar(dir: &Path, salida: &mut Vec<PathBuf>) -> Result<(), Report> {
    for e in std::fs::read_dir(dir)? {
        let r = e?.path();
        if r.is_dir() { juntar(&r, salida)? } else { salida.push(r) }
    }
    Ok(())
}

/// Encabezado de un archivo dentro del zip que se transmite, sin compresión.
pub fn cabecera(nombre: &str, datos: &[u8]) -> Result<Vec<u8>, Report> {
    const EXTRA: [u8; 32] = [
        0x55, 0x54, 0x0d, 0x00, 0x07, 0xf3, 0xa2, 0xec, 0x60, 0xf6, 0xa2, 0xec, 0x60, 0xf3, 0xa2, 0xec, 0x60, 0x75,
        0x78, 0x0b, 0x00, 0x01, 0x04, 0xf5, 0x01, 0x00, 0x00, 0x04, 0x14, 0x00, 0x00, 0x00,
    ];
    let largo = u32::try_from(datos.len())?;
    let mut h = Vec::with_capacity(62 + nombre.len());
    h.extend(0x04034b50u32.to_le_bytes());
    for v in [20u16, 0, 0, 0xbdef, 0x52ec] {
        h.extend(v.to_le_bytes());
    }
    for v in [crc(datos), largo, largo] {
        h.extend(v.to_le_bytes());
    }
    h.extend(u16::try_from(nombre.len())?.to_le_bytes());
    h.extend((EXTRA.len() as u16).to_le_bytes());
    h.extend(nombre.as_bytes());
    h.extend(EXTRA);
    Ok(h)
}

pub fn crc(d: &[u8]) -> u32 {
    let mut c = !0u32;
    for b in d {
        c ^= *b as u32;
        for _ in 0..8 {
            c = if c & 1 == 1 { (c >> 1) ^ 0xedb8_8320 } else { c >> 1 };
        }
    }
    !c
}
