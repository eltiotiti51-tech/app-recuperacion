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
