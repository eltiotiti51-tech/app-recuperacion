"""Tres cambios a SideStore:

1. Pide a Apple el permiso de Salud (HealthKit) para las apps que lo declaran.
2. Se presenta ante Apple con los mismos datos que iloader. Con los de fábrica
   ("macOS") Apple responde 503 desde el 20 de noviembre de 2026.
3. Dice qué programa inicia la sesión. Sin eso Apple responde -20970 desde el 25 de
   diciembre de 2026. Es el cambio de olivame, SideStore/SideSign#13, sin modificar.
"""
import pathlib
import subprocess
import sys

base = pathlib.Path(sys.argv[1])
parche = pathlib.Path(__file__).resolve().parent / "inicio-de-sesion.patch"
subprocess.run(["git", "apply", "--verbose", str(parche)], cwd=base / "Dependencies/SideSign", check=True)


def cambiar(archivo, cambios):
    ruta = base / archivo
    texto = ruta.read_text()
    for viejo, nuevo in cambios:
        if texto.count(viejo) != 1:
            sys.exit(f"{archivo}: no encontré una sola vez {viejo!r}")
        texto = texto.replace(viejo, nuevo)
    ruta.write_text(texto)


cambiar("Dependencies/SideSign/Sources/Models/Entitlement.swift", [
    ('    static let freeEntitlements: Set<Entitlement> = [\n',
     '    static let freeEntitlements: Set<Entitlement> = [\n        .healthKit,\n'),
    ('    static let paidEntitlements: Set<Entitlement> = [\n',
     '    static let paidEntitlements: Set<Entitlement> = [\n        .healthKit,\n'),
])
cambiar("Dependencies/SideSign/Sources/Models/Feature.swift", [
    ('        switch entitlement {\n',
     '        switch entitlement {\n        case .healthKit:                       self = .healthKit\n'),
    ('    static let freeFeatures: Set<Feature> = [\n',
     '    static let healthKit: Feature = "HK421J6T7P"\n\n'
     '    static let freeFeatures: Set<Feature> = [\n        .healthKit,\n'),
    ('    static let paidFeatures: Set<Feature> = [\n',
     '    static let paidFeatures: Set<Feature> = [\n        .healthKit,\n'),
])
cambiar("Dependencies/SideSign/Sources/Constants.swift", [
    ("defaultClientInfo     = AnisetteConstants.defaultClientInfo",
     'defaultClientInfo     = "<MacBookPro17,1> <Mac OS X;27.2.1;26B131> <com.apple.AuthKit/1 (com.apple.akd/1.0)>"'),
    ("defaultUserAgent      = AnisetteConstants.defaultUserAgent",
     'defaultUserAgent      = "akd/1.0 CFNetwork/3896.200.61 Darwin/27.2.0"'),
])
# Genera esos datos en un servidor, igual que iloader, y no en el teléfono.
cambiar("AltStore/Core/Extensions/UserDefaults+AltStore.swift", [
    ("#keyPath(UserDefaults.useOnDeviceAnisette): true,", "#keyPath(UserDefaults.useOnDeviceAnisette): false,"),
])
print("Parche aplicado")
