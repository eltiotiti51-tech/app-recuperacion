import Foundation

/// Rato de la noche en que subió el pulso o hubo movimiento. Es una estimación: no prueba que haya despertado.
struct Rato: Codable, Equatable {
    var a: Double
    var b: Double
    var pulso: Bool
    var movimiento: Bool
    var posibleDespertar: Bool { pulso && movimiento }
}

/// Una medida de la noche contra las noches anteriores de la misma persona.
struct Signo: Codable, Identifiable {
    enum Tipo: String, Codable, CaseIterable { case pulso, hrv, respiracion, horas }
    var id: String { tipo.rawValue }
    var tipo: Tipo
    var valor: Double
    var rango: Rango?
    var z: Double?
    /// Noches anteriores con que se compara.
    var noches: Int

    static let ancho = 1.5
    var fuera: Bool { abs(z ?? 0) > Signo.ancho }
    /// Se sale hacia el lado del cansancio.
    var cansancio: Bool {
        guard let z, fuera else { return false }
        return tipo == .hrv || tipo == .horas ? z < 0 : z > 0
    }
}

enum Inquietud {
    static let subida = 10.0

    static func ratos(_ n: Noche, pulso: [Muestra], pasos: [Tramo]) -> [Rato] {
        // Al dormirse y al despertar el pulso cambia solo.
        let desde = n.a + 900, hasta = n.b - 600
        guard hasta - desde > 3600 else { return [] }
        let q = Array(pulso.corte(n.a, n.b) { $0.t })
        var marcas: [(a: Double, b: Double, pulso: Bool)] = []
        for m in q where m.t >= desde && m.t <= hasta {
            let cerca = q.corte(m.t - 1800, m.t + 1800) { $0.t }.map(\.v)
            if cerca.count >= 4, m.v - Est.mediana(cerca) >= subida { marcas.append((m.t, m.t, true)) }
        }
        for p in pasos.corte(desde - 1800, hasta, { $0.a }) where p.v >= 5 && p.b > desde { marcas.append((max(desde, p.a), min(hasta, p.b), false)) }
        marcas.sort { $0.a < $1.a }
        var r: [Rato] = []
        for m in marcas where !n.despierto.contains(where: { m.a <= $0.b && m.b >= $0.a }) {
            if let u = r.last, m.a - u.b <= 900 {
                r[r.count - 1] = Rato(a: u.a, b: max(u.b, m.b), pulso: u.pulso || m.pulso, movimiento: u.movimiento || !m.pulso)
            } else { r.append(Rato(a: m.a, b: m.b, pulso: m.pulso, movimiento: !m.pulso)) }
        }
        return r
    }
}
