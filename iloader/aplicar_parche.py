"""Hace que iloader pida a Apple el permiso de Salud (HealthKit) para la app de recuperación.

Uso: aplicar_parche.py <carpeta de iloader> <carpeta de isideload>
"""
import json
import pathlib
import sys

iloader, isideload = (pathlib.Path(p) for p in sys.argv[1:3])


def cambiar(ruta, cambios):
    texto = ruta.read_text(encoding="utf-8")
    for viejo, nuevo in cambios:
        if texto.count(viejo) != 1:
            sys.exit(f"{ruta.name}: no encontré una sola vez {viejo!r}")
        texto = texto.replace(viejo, nuevo)
    ruta.write_text(texto, encoding="utf-8", newline="\n")


cambiar(isideload / "src/sideload/sideloader.rs", [
    ("""                warn!("Failed to read entitlements from {}", app_id.identifier);
            }
""", """                warn!("Failed to read entitlements from {}", app_id.identifier);
            }

            if app_id.identifier.starts_with("cl.casanueva.") {
                let updated = self
                    .dev_session
                    .update_app_id(
                        &team,
                        app_id,
                        plist::Dictionary::from_iter([(
                            "HK421J6T7P".to_string(),
                            plist::Value::Boolean(true),
                        )]),
                        None,
                    )
                    .await
                    .context("Apple rechazo activar el permiso de Salud (HealthKit)")?;
                app_id.features = updated.features;
                info!("HealthKit solicitado para {}", app_id.identifier);
            }
"""),
])

cargo = iloader / "src-tauri/Cargo.toml"
cargo.write_text(
    cargo.read_text(encoding="utf-8")
    + f"\n[patch.crates-io]\nisideload = {{ path = {json.dumps(isideload.resolve().as_posix())} }}\n",
    encoding="utf-8", newline="\n")

# Otro nombre en la ventana y una versión alta, para que no se reemplace por la oficial.
conf = iloader / "src-tauri/tauri.conf.json"
datos = json.loads(conf.read_text(encoding="utf-8"))
datos["version"] = "99.0.0"
datos["app"]["windows"][0]["title"] = "iloader Salud"
conf.write_text(json.dumps(datos, indent=2), encoding="utf-8")
print("Parche aplicado")
