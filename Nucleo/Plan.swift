import Foundation

/// Qué avisos corresponden en los próximos días.
enum Plan {
    struct Item: Equatable { var id: String; var t: Double; var titulo: String; var texto: String }

    private static let dias = 5
    static let ids = (0...dias).flatMap { ["dormir-\($0)", "manana-\($0)"] } + ["renovar-1", "renovar-2"]

    static func crear(_ r: Resultado?, encendidos: Set<String>, vence: Double?, ahora: Double) -> [Item] {
        var q: [Item] = []
        let hoy = Cal.dia(ahora)
        // Los minutos de la noche se cuentan desde las 18:00 del día anterior.
        func hora(_ d: Dia, _ m: Double) -> Double { Cal.inicio(d) - 6 * 3600 + m * 60 }
        for k in 0...dias {
            let d = Cal.sumar(hoy, k)
            if encendidos.contains("dormir"), let m = r?.dormirCerca, let r {
                q.append(Item(id: "dormir-\(k)", t: hora(d, m - 45), titulo: "Prepárate para dormir", texto: "Duérmete cerca de las \(F.horaNoche(m)) para completar \(F.duracion(r.necesidadHoy))."))
            }
            if encendidos.contains("manana") {
                // Sin costumbre conocida, un poco después de las 11, cuando el reloj ya suele haber guardado la noche.
                let m = r?.habitualDespertar.map { $0 + 15 } ?? 17.25 * 60
                let hecho = k == 0 && r?.hoy?.dia == d && r?.hoy?.recuperacion != nil
                if !hecho { q.append(Item(id: "manana-\(k)", t: hora(d, m), titulo: "Tu recuperación de hoy", texto: "Haz Respirar 1 minuto en el reloj y abre Zenit para verla.")) }
            }
        }
        if encendidos.contains("renovar"), let v = vence {
            for k in [2, 1] {
                // A las 12:00, para que alcance a hacerlo de día.
                let t = Cal.inicio(Cal.sumar(Cal.dia(v), -k)) + 12 * 3600
                q.append(Item(id: "renovar-\(k)", t: t, titulo: k == 2 ? "Zenit vence en 2 días" : "Zenit vence mañana",
                              texto: "Conecta LocalDevVPN y, en SideStore, toca My Apps y Refresh All."))
            }
        }
        return q.filter { $0.t > ahora + 60 }
    }
}
