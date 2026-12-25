import Foundation

/// Encuentra la noche buscando el tramo más largo de pulso bajo y casi sin pasos.
enum DetectorSueno {
    static let bin = 600.0

    /// Valores elegidos comparando con 101 noches registradas con el modo Sueño:
    /// error típico de 29 min al dormirse y 17 min al despertar.
    struct Ajuste { var k = 0.8; var hueco = 1; var pasos = 15.0; var minimo = 180.0; var contexto = 7.0 }

    static func detectar(_ d: Dia, _ datos: Datos, hasta: Double = .infinity, _ aj: Ajuste = Ajuste()) -> (a: Double, b: Double, despierto: [Horario])? {
        let t0 = Cal.inicio(d) - 6 * 3600
        let n = 144
        let fin = min(t0 + Double(n) * bin, hasta)
        let pulso = datos.pulso.corte(t0, fin) { $0.t }
        guard pulso.count >= 40 else { return nil }

        var grupos = [[Double]](repeating: [], count: n)
        for m in pulso { grupos[min(n - 1, Int((m.t - t0) / bin))].append(m.v) }
        let x: [Double?] = grupos.map { $0.isEmpty ? nil : Est.mediana($0) }

        var pasos = [Double](repeating: 0, count: n)
        for p in datos.pasos.corte(t0 - 3600, fin, { $0.a }) where p.b >= t0 {
            let i = max(0, Int((p.a - t0) / bin)), j = min(n - 1, Int((p.b - t0) / bin))
            guard i <= j else { continue }
            for k in i...j { pasos[k] += p.v / Double(j - i + 1) }
        }

        let validos = x.compactMap { $0 }
        guard validos.count >= 24 else { return nil }
        // Si solo hay datos de la noche, el pulso de los días anteriores dice qué es "alto".
        var comparar = validos
        if aj.contexto > 0 {
            let previos = datos.pulso.corte(t0 - aj.contexto * 86400, t0) { $0.t }.map(\.v)
            if previos.count > 60 { comparar += [Est.percentil(previos, 0.6)] }
        }
        let bajo = Est.percentil(validos, 0.05)
        var alto = Est.percentil(validos, 0.6)
        if aj.contexto > 0, comparar.count > validos.count { alto = max(alto, min(comparar.last!, bajo + 22)) }
        // Sin una semana previa (primera noche, o días sin usar el reloj) casi todo el pulso es de la noche:
        // se usa la diferencia típica con el día. Sin esto se perdían 9 de cada 10 noches.
        else if aj.contexto > 0 { alto = max(alto, bajo + 25) }
        let limite = bajo + aj.k * (alto - bajo)

        var quieto = [Bool](repeating: false, count: n)
        for i in 0..<n {
            let vecinos = (max(0, i - 1)...min(n - 1, i + 1)).compactMap { x[$0] }
            quieto[i] = !vecinos.isEmpty && Est.mediana(vecinos) <= limite && pasos[i] < aj.pasos
        }

        var bloques: [(Int, Int)] = []
        var i = 0
        while i < n {
            if quieto[i] {
                var j = i
                while j + 1 < n, quieto[j + 1] { j += 1 }
                if let u = bloques.last, i - u.1 - 1 <= aj.hueco { bloques[bloques.count - 1].1 = j } else { bloques.append((i, j)) }
                i = j
            }
            i += 1
        }
        guard let m = bloques.max(by: { $0.1 - $0.0 < $1.1 - $1.0 }),
              Double(m.1 - m.0 + 1) * bin / 60 >= aj.minimo else { return nil }
        // Un rato corto y quieto antes de las 21:00 es reposo, no la noche.
        if m.0 < 18, m.1 - m.0 < 24 { return nil }
        let despierto = (m.0...m.1).filter { !quieto[$0] }.map { Horario(a: t0 + Double($0) * bin, b: t0 + Double($0 + 1) * bin) }
        return (t0 + Double(m.0) * bin, t0 + Double(m.1 + 1) * bin, unir(despierto))
    }

    /// Sueño que ya registró el Watch con el modo Sueño.
    static func deSalud(_ d: Dia, _ datos: Datos) -> (a: Double, b: Double, despierto: [Horario])? {
        let t0 = Cal.inicio(d) - 6 * 3600
        let q = unir(datos.sueno.corte(t0, t0 + 86400) { $0.a }.map { Horario(a: $0.a, b: $0.b) })
        guard let a = q.first?.a, let b = q.last?.b, b - a >= 3 * 3600 else { return nil }
        let huecos = zip(q, q.dropFirst()).map { Horario(a: $0.b, b: $1.a) }.filter { $0.b - $0.a >= 60 }
        return (a, b, huecos)
    }

    static func unir(_ x: [Horario]) -> [Horario] {
        var r: [Horario] = []
        for h in x.sorted(by: { $0.a < $1.a }) {
            if let u = r.last, h.a <= u.b { r[r.count - 1].b = max(u.b, h.b) } else { r.append(h) }
        }
        return r
    }

    static func noche(_ d: Dia, _ datos: Datos, _ registro: Registro, hasta: Double) -> Noche? {
        var base: (a: Double, b: Double, despierto: [Horario])?
        var origen = Noche.Origen.salud
        base = deSalud(d, datos)
        if base == nil {
            origen = .detectado
            base = detectar(d, datos, hasta: hasta)
        }
        if let h = registro.horarios[d], h.b > h.a {
            origen = .corregido
            base = (h.a, h.b, (base?.despierto ?? []).filter { $0.a > h.a && $0.b < h.b })
        }
        guard let r = base else { return nil }
        let total = (r.b - r.a) / 60
        let fuera = r.despierto.reduce(0) { $0 + ($1.b - $1.a) } / 60
        return Noche(a: r.a, b: r.b, despierto: r.despierto, origen: origen,
                     minutos: max(0, total - fuera), eficiencia: total > 0 ? max(0, 1 - fuera / total) : 0)
    }
}
