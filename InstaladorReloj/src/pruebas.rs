use std::path::Path;

use apple_codesign_quick::{ProvisioningProfile, RustCryptoCmsSigner};
use idevice::Idevice;
use plist::{Dictionary, Value};
use tokio::io::{AsyncReadExt, AsyncWriteExt};

use crate::{cuenta, reloj, sacar, Temporal};

fn u16_(b: &[u8]) -> usize {
    u16::from_le_bytes([b[0], b[1]]) as usize
}
fn u32_(b: &[u8]) -> usize {
    u32::from_le_bytes([b[0], b[1], b[2], b[3]]) as usize
}

async fn responder(c: &mut tokio::io::DuplexStream, d: Dictionary) {
    let mut b = Vec::new();
    Value::Dictionary(d).to_writer_xml(&mut b).unwrap();
    c.write_all(&(b.len() as u32).to_be_bytes()).await.unwrap();
    c.write_all(&b).await.unwrap();
}

fn avance(clave: &str, v: Value) -> Dictionary {
    let mut x = Dictionary::new();
    x.insert(clave.into(), v);
    let mut d = Dictionary::new();
    d.insert("InstallProgressDict".into(), Value::Dictionary(x));
    d
}

/// Un reloj de mentira que lee la transmisión como lo hace el de verdad.
async fn mandar(app: &Path, rechaza: bool) -> (Vec<(String, Vec<u8>)>, Result<(), String>, Vec<u64>) {
    let (a, mut b) = tokio::io::duplex(1 << 16);
    let lector = tokio::spawn(async move {
        let mut l = [0; 4];
        b.read_exact(&mut l).await.unwrap();
        let mut p = vec![0; u32::from_be_bytes(l) as usize];
        b.read_exact(&mut p).await.unwrap();
        let inicio: Dictionary = plist::from_bytes(&p).unwrap();
        assert_eq!(inicio["MediaSubdir"].as_string(), Some("PublicStaging/ZenitReloj.app.ipa"));
        let mut v = Vec::new();
        loop {
            b.read_exact(&mut l).await.unwrap();
            if l == [0x50, 0x4b, 1, 2] {
                break;
            }
            assert_eq!(l, [0x50, 0x4b, 3, 4]);
            let mut h = [0; 26];
            b.read_exact(&mut h).await.unwrap();
            let (crc, largo, n, x) = (u32_(&h[10..]), u32_(&h[14..]), u16_(&h[22..]), u16_(&h[24..]));
            assert_eq!(largo, u32_(&h[18..]));
            let mut nombre = vec![0; n];
            b.read_exact(&mut nombre).await.unwrap();
            let mut extra = vec![0; x];
            b.read_exact(&mut extra).await.unwrap();
            let mut d = vec![0; largo];
            b.read_exact(&mut d).await.unwrap();
            assert_eq!(reloj::crc(&d) as usize, crc);
            v.push((String::from_utf8(nombre).unwrap(), d));
        }
        responder(&mut b, avance("PercentComplete", 40.into())).await;
        if rechaza {
            responder(&mut b, avance("Error", "ApplicationVerificationFailed".into())).await;
        } else {
            let mut d = Dictionary::new();
            d.insert("Status".into(), "DataComplete".into());
            responder(&mut b, d).await;
        }
        v
    });
    let vistos = std::sync::Mutex::new(vec![]);
    let mut c = Idevice::new(Box::new(a), "prueba");
    let r = reloj::transmitir(&mut c, app, &|n| vistos.lock().unwrap().push(n)).await;
    (lector.await.unwrap(), r.map_err(|e| e.to_string()), vistos.into_inner().unwrap())
}

fn leer(f: &str) -> Vec<u8> {
    std::fs::read(Path::new(&std::env::var("ZENIT_PRUEBA").unwrap()).join(f)).unwrap()
}

#[tokio::test]
async fn firma_y_transmite() {
    let t = Temporal::nueva().unwrap();
    let app = sacar(crate::APP, &t.0).unwrap();
    let datos = leer("p.mobileprovision");
    let perfil = ProvisioningProfile::parse(&datos).unwrap();
    let firmante = RustCryptoCmsSigner::from_der(&leer("k.der"), &leer("c.der"), std::iter::empty::<Vec<u8>>()).unwrap();
    let id = "cl.casanueva.zenit.reloj.TEAM123456";
    cuenta::revisar(&perfil, id, "ABC123").unwrap();
    assert!(cuenta::revisar(&perfil, id, "OTRO").unwrap_err().to_string().contains("sin tu reloj"));
    assert!(cuenta::revisar(&perfil, "otra.app", "ABC123").is_err());
    cuenta::firmar_app(&app, id, "TEAM123456", &datos, &perfil, &firmante).unwrap();
    if let Ok(copia) = std::env::var("ZENIT_COPIA") {
        for f in ["Info.plist", "ZenitReloj", "Z", "embedded.mobileprovision", "_CodeSignature/CodeResources"] {
            if app.join(f).exists() {
                std::fs::copy(app.join(f), Path::new(&copia).join(f.replace('/', "_"))).unwrap();
            }
        }
    }
    let info: Dictionary = plist::from_file(app.join("Info.plist")).unwrap();
    assert_eq!(info["CFBundleIdentifier"].as_string(), Some(id));

    let (v, r, pasos) = mandar(&app, false).await;
    r.unwrap();
    assert_eq!(pasos, [40, 100]);
    assert_eq!(v[0].0, "META-INF/");
    assert_eq!(v[1].0, "META-INF/com.apple.ZipMetadata.plist");
    let meta: Dictionary = plist::from_bytes(&v[1].1).unwrap();
    assert_eq!(meta["RecordCount"].as_unsigned_integer(), Some(v.len() as u64));
    assert_eq!(meta["TotalUncompressedBytes"].as_unsigned_integer(), Some(v[2..].iter().map(|x| x.1.len() as u64).sum()));
    for n in ["Info.plist", "embedded.mobileprovision", "_CodeSignature/CodeResources"] {
        let x = v.iter().find(|x| x.0 == format!("Payload/ZenitReloj.app/{n}")).expect(n);
        assert_eq!(x.1, std::fs::read(app.join(n)).unwrap());
    }

    let (_, r, _) = mandar(&app, true).await;
    assert!(r.unwrap_err().contains("ApplicationVerificationFailed"));
    let ruta = t.0.clone();
    drop(t);
    assert!(!ruta.exists());
}

#[test]
fn suma_de_control() {
    assert_eq!(reloj::crc(b"123456789"), 0xcbf4_3926);
}

/// Un reloj de mentira para el permiso: cada conexión contesta su lista y luego se corta.
async fn permiso(guion: &[&[&str]]) -> (Result<(), String>, Vec<String>) {
    let hosts = std::sync::Arc::new(std::sync::Mutex::new(vec![]));
    let mut conexiones = guion.iter().map(|x| x.iter().map(|s| s.to_string()).collect::<Vec<_>>()).collect::<Vec<_>>().into_iter();
    let r = reloj::emparejar(
        async || {
            let respuestas = conexiones.next().ok_or_else(|| rootcause::report!("sin puente"))?;
            let (a, mut b) = tokio::io::duplex(1 << 16);
            let hosts = hosts.clone();
            tokio::spawn(async move {
                for x in respuestas {
                    loop {
                        let mut l = [0; 4];
                        if b.read_exact(&mut l).await.is_err() {
                            return;
                        }
                        let mut p = vec![0; u32::from_be_bytes(l) as usize];
                        b.read_exact(&mut p).await.unwrap();
                        let q: Dictionary = plist::from_bytes(&p).unwrap();
                        let mut d = Dictionary::new();
                        match q.get("Key").and_then(Value::as_string) {
                            Some("DevicePublicKey") => d.insert("Value".into(), Value::Data(include_bytes!("clave_publica_de_prueba.pem").to_vec())),
                            Some(_) => d.insert("Value".into(), "00:11:22:33:44:55".into()),
                            None => {
                                let h = q["PairRecord"].as_dictionary().unwrap()["HostID"].as_string().unwrap().to_string();
                                hosts.lock().unwrap().push(h);
                                if x == "corte" {
                                    return;
                                }
                                if x != "bien" {
                                    d.insert("Error".into(), x.as_str().into());
                                }
                                d.insert("Request".into(), "Pair".into());
                                responder(&mut b, d).await;
                                break;
                            }
                        };
                        responder(&mut b, d).await;
                    }
                }
            });
            Ok(Idevice::new(Box::new(a), "prueba"))
        },
        "COMPUTADOR".into(),
        "BUID",
        std::time::Duration::from_secs(4),
        std::time::Duration::from_millis(5),
    )
    .await;
    let h = hosts.lock().unwrap().clone();
    (r.map(|_| ()).map_err(|e| e.to_string()), h)
}

#[tokio::test]
async fn pide_permiso() {
    let (r, h) = permiso(&[&["PasswordProtected", "corte"], &["PairingDialogResponsePending", "corte"], &["bien"]]).await;
    r.unwrap();
    assert!(h.len() == 5 && h.iter().all(|x| x == "COMPUTADOR"));

    // Rechazo guardado de antes: se presenta una sola vez con otro nombre.
    let (r, h) = permiso(&[&["UserDeniedPairing"], &["PairingDialogResponsePending", "bien"]]).await;
    r.unwrap();
    assert!(h[0] == "COMPUTADOR" && h[1] != h[0] && h[1] == h[2]);
    let (r, h) = permiso(&[&["UserDeniedPairing"], &["UserDeniedPairing"]]).await;
    assert!(r.unwrap_err().contains("sin preguntar") && h.len() == 2);

    // Si la persona toca No confiar, no se insiste.
    let (r, h) = permiso(&[&["PairingDialogResponsePending", "UserDeniedPairing"]]).await;
    assert!(r.unwrap_err().contains("No confiar") && h.len() == 2);

    let (r, _) = permiso(&[&["corte"]]).await;
    assert!(r.unwrap_err().contains("Cortes"));
}
