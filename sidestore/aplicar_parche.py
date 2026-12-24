"""Hace que SideStore pida a Apple el permiso de Salud (HealthKit) para las apps que lo declaran."""
import pathlib
import sys

raiz = pathlib.Path(sys.argv[1]) / "Dependencies/SideSign/Sources/Models"


def cambiar(archivo, cambios):
    ruta = raiz / archivo
    texto = ruta.read_text()
    for viejo, nuevo in cambios:
        if texto.count(viejo) != 1:
            sys.exit(f"{archivo}: no encontré una sola vez {viejo!r}")
        texto = texto.replace(viejo, nuevo)
    ruta.write_text(texto)


cambiar("Entitlement.swift", [
    ('    static let freeEntitlements: Set<Entitlement> = [\n',
     '    static let healthKit: Entitlement = "com.apple.developer.healthkit"\n\n'
     '    static let freeEntitlements: Set<Entitlement> = [\n        .healthKit,\n'),
    ('    static let paidEntitlements: Set<Entitlement> = [\n',
     '    static let paidEntitlements: Set<Entitlement> = [\n        .healthKit,\n'),
])
cambiar("Feature.swift", [
    ('        switch entitlement {\n',
     '        switch entitlement {\n        case .healthKit:                       self = .healthKit\n'),
    ('    static let freeFeatures: Set<Feature> = [\n',
     '    static let healthKit: Feature = "HK421J6T7P"\n\n'
     '    static let freeFeatures: Set<Feature> = [\n        .healthKit,\n'),
    ('    static let paidFeatures: Set<Feature> = [\n',
     '    static let paidFeatures: Set<Feature> = [\n        .healthKit,\n'),
])
print("Parche aplicado")
