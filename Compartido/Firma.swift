import Foundation

/// Lee el perfil que Apple entregó al instalar, para saber si trae el permiso de Salud.
struct Firma {
    enum Estado { case conSalud, sinSalud, desconocido }

    let estado: Estado
    let emitido: Date?
    let vence: Date?
    /// Espacio que comparten la app y sus widgets. SideStore le agrega el equipo al final del nombre.
    var grupo: String?

    static func leer() -> Firma {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let datos = try? Data(contentsOf: url),
              let inicio = datos.range(of: Data("<?xml".utf8)),
              let fin = datos.range(of: Data("</plist>".utf8), in: inicio.lowerBound..<datos.endIndex),
              let raiz = try? PropertyListSerialization.propertyList(
                  from: datos.subdata(in: inicio.lowerBound..<fin.upperBound), format: nil) as? [String: Any]
        else { return Firma(estado: .desconocido, emitido: nil, vence: nil, grupo: nil) }

        let permisos = raiz["Entitlements"] as? [String: Any] ?? [:]
        let tiene = permisos["com.apple.developer.healthkit"] as? Bool ?? false
        return Firma(estado: tiene ? .conSalud : .sinSalud,
                     emitido: raiz["CreationDate"] as? Date,
                     vence: raiz["ExpirationDate"] as? Date,
                     grupo: (permisos["com.apple.security.application-groups"] as? [String])?.first { $0.contains(Buzon.base) })
    }
}
