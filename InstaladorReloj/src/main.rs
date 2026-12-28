//! Instala Zenit en el Apple Watch a través del iPhone conectado por cable.
//! No instala, cambia ni borra nada en el iPhone.

mod cuenta;
mod reloj;

use std::{
    io::{Cursor, Write},
    path::{Path, PathBuf},
};

use rootcause::prelude::*;

pub const ID: &str = "cl.casanueva.zenit.reloj";
/// ZenitReloj.app compilada para el reloj, sin firma.
static APP: &[u8] = include_bytes!(env!("ZENIT_RELOJ_ZIP"));

pub fn preguntar(texto: &str) -> Result<String, Report> {
    print!("{texto}");
    std::io::stdout().flush()?;
    let mut s = String::new();
    if std::io::stdin().read_line(&mut s)? == 0 {
        bail!("No hay teclado disponible");
    }
    Ok(s.trim().to_string())
}

/// Carpeta temporal que se borra sola, también si algo falla.
struct Temporal(PathBuf);
impl Temporal {
    fn nueva() -> Result<Self, Report> {
        let t = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH)?.as_nanos();
        let r = std::env::temp_dir().join(format!("zenit-reloj-{}-{t}", std::process::id()));
        std::fs::create_dir(&r)?;
        Ok(Self(r))
    }
}
impl Drop for Temporal {
    fn drop(&mut self) {
        let _ = std::fs::remove_dir_all(&self.0);
    }
}

fn sacar(zip: &[u8], a: &Path) -> Result<PathBuf, Report> {
    zip::ZipArchive::new(Cursor::new(zip))?.extract(a)?;
    let app = a.join("ZenitReloj.app");
    if !app.join("Info.plist").is_file() {
        bail!("El instalador está incompleto: falta la app del reloj");
    }
    Ok(app)
}

async fn probar() -> Result<(), Report> {
    println!("\n1. Busco el iPhone…");
    let p = reloj::iphone().await?;
    println!("2. Busco el reloj enlazado…");
    let r = reloj::buscar(&p).await?;
    println!("   Encontrado: {} ({}, watchOS {})", r.nombre, r.modelo, r.version);
    println!("3. Le hablo al reloj. Si pregunta, toca Confiar en el reloj…");
    let hecho = async {
        let mut e = reloj::enlazar(&p).await?;
        println!("   Responde: {} con watchOS {}, procesador {}",
            e.dato("ProductType").await, e.dato("ProductVersion").await, e.dato("CPUArchitecture").await);
        println!("4. Pregunto si recibe apps por esta vía…");
        e.acepta_apps().await
    }
    .await;
    reloj::terminar(&p).await;
    hecho?;
    println!("\n   RESULTADO: BIEN. El reloj recibe apps por esta vía. Se puede instalar.");
    Ok(())
}

async fn instalar() -> Result<(), Report> {
    println!("\nUsa la cuenta de Apple que hiciste solo para el reloj, no la de SideStore ni la principal.");
    println!("La clave no se guarda ni queda en el registro.\n");
    let p = reloj::iphone().await?;
    let r = reloj::buscar(&p).await?;
    println!("   Reloj: {} ({}, watchOS {})\n", r.nombre, r.modelo, r.version);
    let correo = preguntar("   Correo de la cuenta: ")?;
    let clave = rpassword::prompt_password("   Clave (no se ve al escribir): ")?;
    println!("\n1. Entro a la cuenta…");
    let mut c = cuenta::Cuenta::entrar(&correo, &clave).await?;
    drop(clave);
    println!("2. Preparo la app…");
    let t = Temporal::nueva()?;
    let app = sacar(APP, &t.0)?;
    let vence = c.firmar(&app, &r.udid, &r.nombre).await?;
    println!("3. La mando al reloj. Déjalo puesto, desbloqueado y cerca del iPhone…");
    println!("   Si pregunta, toca Confiar en el reloj.");
    let hecho = async {
        let mut e = reloj::enlazar(&p).await?;
        e.instalar(&p, &app, |n| println!("   {n} %")).await
    }
    .await;
    reloj::terminar(&p).await;
    hecho?;
    println!("\n   RESULTADO: LISTO. Busca Zenit en las apps del reloj.");
    println!("   Vence el {}. Antes de eso, abre este programa y repite la opción 2.", &vence[..10.min(vence.len())]);
    Ok(())
}

fn registro() {
    let Some(ruta) = std::env::current_exe().ok().and_then(|e| Some(e.parent()?.join("registro-zenit-reloj.txt"))) else {
        return;
    };
    if let Ok(f) = std::fs::File::create(ruta) {
        let nivel = tracing_subscriber::filter::LevelFilter::INFO;
        let _ = tracing_subscriber::fmt().with_max_level(nivel).with_ansi(false).with_writer(std::sync::Mutex::new(f)).try_init();
    }
}

#[tokio::main]
async fn main() {
    registro();
    #[allow(deprecated)]
    let _ = rustls::crypto::ring::default_provider().install_default();
    let _ = isideload::init();
    println!("Zenit para Apple Watch {}", env!("CARGO_PKG_VERSION"));
    println!("Conecta por cable el iPhone enlazado con tu reloj. En el iPhone no se instala nada.");
    loop {
        println!("\n  1. Probar la conexión con el reloj (no pide cuenta)");
        println!("  2. Instalar o renovar Zenit en el reloj");
        println!("  3. Salir");
        let r = match preguntar("\nElige 1, 2 o 3: ").as_deref() {
            Ok("1") => probar().await,
            Ok("2") => instalar().await,
            Ok("3") | Err(_) => return,
            _ => continue,
        };
        if let Err(e) = r {
            tracing::error!("{e:?}");
            println!("\n   NO RESULTÓ:\n{e}\n\n   Mándale a Claude una foto de esta ventana.");
        }
    }
}

#[cfg(test)]
mod pruebas;
