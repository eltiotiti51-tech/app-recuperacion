import Foundation
import UserNotifications

/// Avisos locales. Si el iPhone está bloqueado y el reloj puesto, llegan al reloj.
enum Avisos {
    enum Tipo: String, CaseIterable, Identifiable {
        case dormir, manana, renovar
        var id: String { rawValue }
        var clave: String { "aviso-" + rawValue }
        var nombre: String {
            switch self {
            case .dormir: return "Hora de acostarse"
            case .manana: return "Ver mi recuperación"
            case .renovar: return "Renovar la app"
            }
        }
        var detalle: String {
            switch self {
            case .dormir: return "45 minutos antes de la hora que te conviene. Parte cuando Zenit tenga 3 noches."
            case .manana: return "Poco después de tu hora habitual de despertar."
            case .renovar: return "Dos días antes de que venza y el día anterior."
            }
        }
        var encendido: Bool { UserDefaults.standard.bool(forKey: clave) }
    }

    static func pedir() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Rehace todo con lo último calculado. Se llama después de cada cálculo.
    static func programar(_ r: Resultado?, _ ahora: Date = Date()) async {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: Plan.ids)
        guard Tipo.allCases.contains(where: \.encendido) else { return }
        let encendidos = Set(Tipo.allCases.filter(\.encendido).map(\.rawValue))
        for a in Plan.crear(r, encendidos: encendidos, vence: Firma.leer().vence?.timeIntervalSince1970, ahora: ahora.timeIntervalSince1970) {
            let n = UNMutableNotificationContent()
            n.title = a.titulo
            n.body = a.texto
            n.sound = .default
            let cuando = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: a.t))
            try? await c.add(UNNotificationRequest(identifier: a.id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: cuando, repeats: false)))
        }
    }
}
