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
    static let nochesAjuste = 14

    /// Cuánto subió el pulso cerca de `t` sobre lo típico de esa hora.
    static func alza(_ t: Double, _ pulso: [Muestra]) -> Double? {
        let v = pulso.corte(t - 600, t + 600) { $0.t }.compactMap { m -> Double? in
            let q = pulso.corte(m.t - 1800, m.t + 1800) { $0.t }.map(\.v)
            return q.count < 4 ? nil : m.v - Est.mediana(q)
        }
        return v.max()
    }

    /// Con dos semanas de respuestas busca la subida que mejor separa los despertares de los que no.
    static func ajustar(_ reg: Registro, _ pulso: [Muestra]) -> (Double, Aciertos?) {
        let dias = (reg.despertares ?? [:]).filter { !$0.value.isEmpty }
        guard !dias.isEmpty else { return (subida, nil) }
        let q = dias.values.flatMap { $0 }
        var a = Aciertos(si: q.filter { !$0.agregado && $0.respuesta == .si }.count, no: q.filter { !$0.agregado && $0.respuesta == .no }.count,
                         perdidos: q.filter { $0.agregado && $0.respuesta == .si }.count, noches: dias.count)
        let si = q.filter { $0.respuesta == .si }.compactMap { alza($0.t, pulso) }, no = q.filter { $0.respuesta == .no }.compactMap { alza($0.t, pulso) }
        guard a.noches >= nochesAjuste, si.count >= 4, no.count >= 4 else { return (subida, a) }
        func acierto(_ u: Double) -> Double { Double(si.filter { $0 >= u }.count) / Double(si.count) + Double(no.filter { $0 < u }.count) / Double(no.count) }
        let mejor = stride(from: 7.0, through: 18, by: 1).max { x, y in
            let (p, q) = (acierto(x), acierto(y))
            return p == q ? abs(x - subida) > abs(y - subida) : p < q
        }!
        a.ajustado = mejor != subida
        return (mejor, a)
    }

    /// Suma a la noche los ratos que la persona confirmó.
    static func aplicar(_ q: [Despertar], a n: inout Noche) {
        let antes = n.despierto.reduce(0) { $0 + $1.b - $1.a } / 60
        for d in q where d.respuesta == .si {
            guard let m = d.minutos, m > 0 else { continue }
            let h = Horario(a: max(n.a, d.t - Double(m) * 30), b: min(n.b, d.t + Double(m) * 30))
            if h.b > h.a { n.despierto.append(h) }
        }
        n.despierto.sort { $0.a < $1.a }
        n.despierto = n.despierto.reduce(into: []) { r, h in
            if let u = r.last, h.a <= u.b { r[r.count - 1].b = max(u.b, h.b) } else { r.append(h) }
        }
        let mas = n.despierto.reduce(0) { $0 + $1.b - $1.a } / 60 - antes
        guard mas > 0 else { return }
        n.minutos = max(0, n.minutos - mas)
        n.eficiencia = max(0, n.eficiencia - mas * 60 / max(1, n.b - n.a))
    }

    static func ratos(_ n: Noche, pulso: [Muestra], pasos: [Tramo], subida: Double = Inquietud.subida) -> [Rato] {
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
