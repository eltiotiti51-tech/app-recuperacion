import Foundation
import UserNotifications

/// Avisos locales. Si el iPhone está bloqueado y el reloj puesto, llegan al reloj.
enum Avisos {
    enum Tipo: String, CaseIterable, Identifiable {
        case respirar, cargar, dormir, diario, renovar
        var id: String { rawValue }
        var clave: String { "aviso-" + rawValue }
        var nombre: String {
            switch self {
            case .respirar: return "Respirar al despertar"
            case .cargar: return "Cargar el reloj"
            case .dormir: return "Hora de acostarse"
            case .diario: return "Completar el diario"
            case .renovar: return "Renovar la app"
            }
        }
        var detalle: String {
            switch self {
            case .dormir: return "45 minutos antes de la hora que te conviene. Parte cuando Zenit tenga 3 noches."
            case .respirar: return "Para no perder la lectura de la mañana."
            case .cargar: return "2 horas antes de la hora de dormir que te conviene."
            case .diario: return "A las 21:30, si te falta algo."
            case .renovar: return "Dos días antes de que venza y el día anterior."
            }
        }
        var encendido: Bool { UserDefaults.standard.bool(forKey: clave) }
    }

    static func pedir() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Rehace todo con lo último calculado. Se llama después de cada cálculo.
    static let claveHora = "aviso-respirar-hora"

    static func programar(_ r: Resultado?, _ registro: Registro) async {
        let ahora = Date()
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: Plan.ids)
        guard Tipo.allCases.contains(where: \.encendido) else { return }
        let encendidos = Set(Tipo.allCases.filter(\.encendido).map(\.rawValue))
        for a in Plan.crear(r, encendidos: encendidos, despertar: UserDefaults.standard.object(forKey: claveHora) as? Int,
                                 diarioCompleto: registro.habitos[Cal.dia(ahora.timeIntervalSince1970)]?.anotados == 6, vence: Firma.leer().vence?.timeIntervalSince1970, ahora: ahora.timeIntervalSince1970) {
            let n = UNMutableNotificationContent()
            n.title = a.titulo
            n.body = a.texto
            n.sound = .default
            let cuando = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: a.t))
            try? await c.add(UNNotificationRequest(identifier: a.id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: cuando, repeats: false)))
        }
    }
}
