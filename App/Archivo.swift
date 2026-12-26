import Foundation
import Security

/// Archivos de la app. Se quedan en el teléfono.
enum Archivo {
    static let carpeta: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    /// Visible en la app Archivos.
    static var hevy: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("hevy.csv") }

    static func leer<T: Decodable>(_ t: T.Type, _ nombre: String) -> T? {
        (try? Data(contentsOf: carpeta.appendingPathComponent(nombre))).flatMap { try? JSONDecoder().decode(t, from: $0) }
    }

    static func guardar<T: Encodable>(_ v: T, _ nombre: String) {
        guard let d = try? JSONEncoder().encode(v) else { return }
        try? d.write(to: carpeta.appendingPathComponent(nombre), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

/// Las claves de Gemini y de Domo van en el llavero del iPhone.
enum Llavero {
    static var gemini: String? {
        get { leer("gemini") }
        set { guardar("gemini", newValue, kSecAttrAccessibleWhenUnlockedThisDeviceOnly) }
    }

    /// También se lee en segundo plano, con el teléfono bloqueado.
    static var domo: String? {
        get { leer("domo") }
        set { guardar("domo", newValue, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly) }
    }

    private static func base(_ cuenta: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "recuperacion", kSecAttrAccount as String: cuenta]
    }

    private static func leer(_ cuenta: String) -> String? {
        var q = base(cuenta), r: AnyObject?
        q[kSecReturnData as String] = true
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    private static func guardar(_ cuenta: String, _ valor: String?, _ acceso: CFString) {
        SecItemDelete(base(cuenta) as CFDictionary)
        guard let v = valor?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return }
        var q = base(cuenta)
        q[kSecValueData as String] = Data(v.utf8)
        q[kSecAttrAccessible as String] = acceso
        SecItemAdd(q as CFDictionary, nil)
    }
}
