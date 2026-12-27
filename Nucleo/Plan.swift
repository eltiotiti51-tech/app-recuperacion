import Foundation

/// Qué avisos corresponden en los próximos días.
enum Plan {
    struct Item: Equatable { var id: String; var t: Double; var titulo: String; var texto: String }

    private static let dias = 5
    static let ids = (0...dias).flatMap { k in ["respirar", "cargar", "dormir", "diario"].map { "\($0)-\(k)" } + (Habito.allCases + [.salida]).map { "habito-\($0.rawValue)-\(k)" } } + ["renovar-1", "renovar-2"]

    /// `despertar`: minutos desde la medianoche elegidos por la persona; nil usa la costumbre.
    static func crear(_ r: Resultado?, _ reg: Registro = Registro(), encendidos: Set<String>, despertar: Int? = nil, vence: Double?, ahora: Double) -> [Item] {
        var q: [Item] = []
        let hoy = Cal.dia(ahora)
        // Los minutos de la noche se cuentan desde las 18:00 del día anterior.
        func hora(_ d: Dia, _ m: Double) -> Double { Cal.inicio(d) - 6 * 3600 + m * 60 }
        func poner(_ id: String, _ k: Int, _ t: Double, _ titulo: String, _ texto: String) {
            if encendidos.contains(id) { q.append(Item(id: "\(id)-\(k)", t: t, titulo: titulo, texto: texto)) }
        }
        let dormir = r?.dormirCerca
        for k in 0...dias {
            let d = Cal.sumar(hoy, k)
            // Sin costumbre conocida, a las 10:00.
            let m = despertar.map { Double($0) + 360 } ?? r?.habitualDespertar ?? 960
            let hecho = k == 0 && r?.hoy?.dia == d && (r?.hoy?.horaRespiro != nil || r?.hoy?.hrvMatinal == true)
            if !hecho { poner("respirar", k, hora(d, m), "Respirar 1 minuto", "Acostado, antes de levantarte. Después abre Zenit para ver tu recuperación.") }
            // Sin costumbre conocida, a las 23:00.
            poner("cargar", k, hora(d, dormir.map { $0 - 120 } ?? 300), "Carga el reloj", "Así alcanza a medir toda tu noche.")
            if let n = dormir, let r {
                poner("dormir", k, hora(d, n - 45), "Prepárate para dormir", "Duérmete cerca de las \(F.horaNoche(n)) para completar \(F.duracion(r.necesidadHoy)).")
            }
            if k > 0 || reg.pendiente(d) { poner("diario", k, Cal.inicio(d) + 21.5 * 3600, "Completa tu diario", "Toma menos de un minuto.") }
            // El iPhone guarda hasta 64 avisos: los hábitos se programan para 4 días.
            for h in reg.seguidos where k < 4 && (k > 0 || (reg.habitos[h.deAnoche ? Cal.sumar(d, -1) : d] ?? Habitos()).falta(h)) {
                guard let m = reg.recordatorios?[h.rawValue] else { continue }
                q.append(Item(id: "habito-\(h.rawValue)-\(k)", t: Cal.inicio(d) + Double(m) * 60, titulo: h.recordatorio.titulo, texto: h.recordatorio.texto))
            }
        }
        if let v = vence {
            for k in [2, 1] {
                // A las 12:00, para que alcance a hacerlo de día.
                poner("renovar", k, Cal.inicio(Cal.sumar(Cal.dia(v), -k)) + 12 * 3600, k == 2 ? "Zenit vence en 2 días" : "Zenit vence mañana",
                      "Conecta LocalDevVPN y, en SideStore, toca My Apps y Refresh All.")
            }
        }
        return q.filter { $0.t > ahora + 60 }
    }
}
