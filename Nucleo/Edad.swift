import Foundation

/// Edad corporal: pasa el riesgo relativo que da cada estudio a años, comparando con una persona promedio de la misma edad.
/// Las tablas son de hombres.
enum Edad {
    static func anos(_ riesgo: Double) -> Double { 10 * log(riesgo) }
    static let tope = 1.5

    // VO₂ máx.
    static let riesgoVO2 = 0.87
    /// Años por cada punto (ml/kg/min).
    static let porPunto = -anos(riesgoVO2) / 3.5
    /// Cuánto se reparte la gente de una misma edad y cuánto se equivoca el reloj.
    static let dispersion = 11.4, errorReloj = 6.2
    static let mesesVO2 = 12.0

    /// Percentiles 10, 25, 50, 75 y 90 medidos en laboratorio.
    static func tabla(_ edad: Double) -> [Double] { edad < 30 ? [32.1, 40.1, 48.0, 55.2, 61.8] : [30.2, 35.9, 42.4, 49.2, 56.5] }
    static func mitad(_ edad: Double) -> Double { edad < 40 ? tabla(edad)[2] : 42.4 - 0.45 * (edad - 35) }

    static func percentil(_ v: Double, _ edad: Double) -> Double {
        interpolar(v, Array(zip(tabla(edad), [10, 25, 50, 75, 90])))
    }

    /// La lectura se acerca a la mitad del grupo según cuánto se puede confiar en ella: menos mientras más antigua.
    static func vo2(_ v: Double, meses: Double, edad: Double) -> (anos: Double, error: Double, bruto: Double) {
        let e2 = errorReloj * errorReloj + 0.72 * meses, p2 = dispersion * dispersion, m = mitad(edad)
        return (porPunto * (m - v) * p2 / (p2 + e2), porPunto * (1 / (1 / p2 + 1 / e2)).squareRoot(), porPunto * (m - v))
    }

    // Fuerza
    static let riesgoFuerza = 0.865
    static let fuerzaPromedio = 0.445 * riesgoFuerza + 0.555
    static func fuerza(_ minutos: Double) -> Double { anos((1 - (1 - riesgoFuerza) * min(1, minutos / 30)) / fuerzaPromedio) }

    // Pasos
    static let pasosTabla: [(Double, Double)] = [(3553, 1), (5801, 0.60), (7842, 0.55), (10901, 0.47)]
    static let pasosPromedio = 6800.0
    static func pasos(_ n: Double) -> Double {
        let q = pasosTabla.map { ($0.0, anos($0.1)) }
        return (interpolar(n, q) - interpolar(pasosPromedio, q)).entre(-tope, tope)
    }

    // Actividad con el reloj, en minutos por semana. Los de zona 4 y 5 valen el doble.
    static let actividadPromedio = 0.469 * 0.69 + 0.531 * 0.845
    static func actividad(_ minutos: Double) -> Double { anos((1 - 0.31 * min(1, minutos / 150)) / actividadPromedio).entre(-tope, tope) }

    static func reposo(_ lpm: Double) -> Double { (anos(1.09) * (lpm - 65) / 10).entre(-tope, tope) }
    static func horas(_ h: Double) -> Double { (anos(1.06) * max(0, 7 - h)).entre(0, tope) }

    // Regularidad: de cada 100 minutos, en cuántos se está igual (dormido o despierto) que 24 horas antes.
    static let sriTabla: [(Double, Double)] = [(65.1, 1), (75.62, 0.80), (80.99, 0.75), (85.22, 0.72), (89.8, 0.70)]
    static func regularidad(_ s: Double) -> Double { interpolar(s, sriTabla.map { ($0.0, anos($0.1 / 0.75)) }).entre(-tope, tope) }

    static func sri(_ dias: [ResumenDia]) -> (valor: Double, pares: Int)? {
        let porDia = Dictionary(dias.compactMap { d in d.noche.map { (d.dia, $0) } }, uniquingKeysWith: { _, y in y })
        var suma = 0.0, n = 0
        func dormido(_ x: Noche, _ d: Dia) -> [Bool] {
            let t0 = Cal.inicio(d) - 6 * 3600
            return (0..<288).map { k in
                let t = t0 + (Double(k) + 0.5) * 300
                return t >= x.a && t < x.b && !x.despierto.contains { t >= $0.a && t < $0.b }
            }
        }
        for (d, x) in porDia {
            guard let y = porDia[Cal.sumar(d, 1)] else { continue }
            let a = dormido(x, d), b = dormido(y, Cal.sumar(d, 1))
            suma += Double(zip(a, b).filter { $0 == $1 }.count) / 288
            n += 1
        }
        return n == 0 ? nil : (200 * suma / Double(n) - 100, n)
    }

    static func interpolar(_ x: Double, _ q: [(Double, Double)]) -> Double {
        guard let p = q.first, let u = q.last else { return 0 }
        if x <= p.0 { return p.1 }
        for (a, b) in zip(q, q.dropFirst()) where x <= b.0 { return a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0) }
        return u.1
    }
}

extension EdadCorporal {
    var acorde: Bool { guard let bajo, let alto else { return abs(estimada - real) < 3 }; return real >= bajo - 0.5 && real <= alto + 0.5 }
    /// "21 a 26"
    var rango: String { guard let bajo, let alto else { return F.n(estimada) }; return "\(F.n(bajo)) a \(F.n(alto))" }
    var rangoCorto: String { rango.replacingOccurrences(of: " a ", with: "–") }
    var titular: String { acorde ? "Acorde a tu edad" : estimada < real ? "Bajo tu edad" : "Sobre tu edad" }
}

extension Motor {
    func edad(_ dias: [ResumenDia]) -> EdadCorporal? {
        guard let real = edadReal else { return nil }
        let largo = factores(dias, real, minimo: 30)
        guard largo.lista.count >= 2 else { return nil }
        let estimada = real + largo.lista.reduce(0) { $0 + $1.anos }
        let error = largo.errores.reduce(0) { $0 + $1 * $1 }.squareRoot()
        var x = EdadCorporal(real: real, estimada: estimada, ritmo: nil, factores: largo.lista.sorted { abs($0.anos) > abs($1.anos) }, faltan: largo.fuera.map(\.nombre))
        (x.bajo, x.alto, x.fuera) = (estimada - error, estimada + error, largo.fuera)
        // En receso los últimos 30 días no dicen cómo vive la persona.
        let mes = Array(dias.suffix(30))
        if mes.contains(where: { registro.receso($0.dia) != nil }) {
            x.pausa = true
        } else {
            // El ritmo compara los mismos factores en ambos períodos.
            let corto = factores(mes, real, minimo: 10).lista
            let comunes = corto.compactMap { c in largo.lista.first { $0.nombre == c.nombre }.map { (c.anos, $0.anos) } }
            if comunes.count >= 3 { x.ritmo = (1 + 0.25 * comunes.reduce(0) { $0 + $1.0 - $1.1 }).entre(0.5, 1.5) }
        }
        return x
    }

    /// Los que no tienen datos suficientes no suman ni restan, pero ensanchan el margen.
    private func factores(_ todos: [ResumenDia], _ edad: Double, minimo: Int) -> (lista: [Factor], fuera: [Factor], errores: [Double]) {
        var lista: [Factor] = [], fuera: [Factor] = [], errores: [Double] = []
        func suma(_ n: String, _ d: String, _ v: Double, _ anos: Double, _ error: Double) { lista.append(Factor(nombre: n, detalle: d, anos: anos, valor: v)); errores.append(error) }
        func falta(_ n: String, _ d: String, _ v: Double? = nil, error: Double) { fuera.append(Factor(nombre: n, detalle: d, anos: 0, valor: v)); errores.append(error) }
        let dias = todos.filter { registro.receso($0.dia) == nil }
        let n = dias.count

        if let u = datos.vo2.last(where: { $0.t <= ahora }), ahora - u.t < Edad.mesesVO2 * 30.4 * 86400 {
            let meses = (ahora - u.t) / 86400 / 30.4, r = Edad.vo2(u.v, meses: meses, edad: edad)
            lista.append(Factor(nombre: "VO₂ máx.", detalle: "\(F.n(u.v, 1)) el \(F.corto(Cal.dia(u.t)))", anos: r.anos, valor: u.v, fecha: u.t, bruto: r.bruto))
            errores.append(r.error)
        } else { falta("VO₂ máx.", datos.vo2.last.map { "\(F.n($0.v, 1)) el \(F.corto(Cal.dia($0.t))) \(Cal.dia($0.t) / 10000)" } ?? "Sin lecturas del reloj", datos.vo2.last?.v, error: Edad.porPunto * Edad.dispersion) }

        if n >= minimo {
            let f = dias.reduce(0) { $0 + $1.minutosFuerza } / Double(n) * 7
            suma("Fuerza", F.duracion(f) + " por semana", f, Edad.fuerza(f), 0.35)
        } else { falta("Fuerza", "Hacen falta \(minimo) días fuera de receso", error: 0.5) }

        // Pasos y minutos en zona miden casi lo mismo: se usa uno solo para no contarlo dos veces.
        let puesto = dias.filter { $0.zonas.reduce(0, +) >= 1 || ($0.esfuerzo != nil && $0.noche != nil) }.count
        let conPasos = dias.map(\.pasos).filter { $0 > 200 }
        if n >= minimo, puesto * 10 >= n * 6 {
            let total: Double = dias.reduce(0) { $0 + $1.zonas[1] + $1.zonas[2] + 2 * ($1.zonas[3] + $1.zonas[4]) }
            let z = total / Double(puesto) * 7
            suma("Actividad", F.duracion(z) + " por semana", z, Edad.actividad(z), 0.4)
            if conPasos.count >= minimo { fuera.append(Factor(nombre: "Pasos", detalle: "Ya van en Actividad", anos: 0, valor: Est.media(conPasos))) }
        } else {
            if conPasos.count >= minimo {
                let p = Est.media(conPasos)
                suma("Pasos", F.miles(p) + " al día", p, Edad.pasos(p), 0.4)
            } else { falta("Pasos", "Hay \(conPasos.count) días de \(minimo)", error: 1) }
            fuera.append(Factor(nombre: "Actividad", detalle: "Reloj puesto \(puesto) de \(n) días", anos: 0))
        }

        let reposo = dias.compactMap { $0.reposo?.valor ?? $0.reposoPropio }
        if reposo.count >= minimo { let m = Est.media(reposo); suma("Pulso en reposo", F.n(m) + " lpm", m, Edad.reposo(m), 0.3) }
        else { falta("Pulso en reposo", reposo.isEmpty ? "Sin lecturas" : "Hay \(reposo.count) días de \(minimo)", reposo.isEmpty ? nil : Est.media(reposo), error: 0.7) }

        let noches = dias.compactMap(\.noche)
        if noches.count >= minimo { let h = Est.media(noches.map(\.minutos)); suma("Horas de sueño", F.duracion(h) + " por noche", h, Edad.horas(h / 60), 0.2) }
        else { falta("Horas de sueño", "Hay \(noches.count) noches de \(minimo)", error: 0.4) }
        let pares = minimo * 2 / 3
        if let s = Edad.sri(dias), s.pares >= pares { suma("Regularidad", "\(F.n(s.valor)) de 100", s.valor, Edad.regularidad(s.valor), 0.4) }
        else { falta("Regularidad", "Faltan noches seguidas", error: 0.8) }
        return (lista, fuera, errores)
    }
}

// MARK: Qué movió la recuperación

/// Una parte del puntaje: cuánto pesa, qué tan bien estuvo (0 a 1) y cuántos puntos movió desde un día normal.
struct Aporte: Codable, Hashable {
    var nombre: String
    var peso: Double
    var nivel: Double
    var puntos: Double
}

enum Aportes {
    /// Lo que da un día en que todo está en lo habitual.
    static let normal = 100 * Est.normal(0.25)

    static func crear(_ partes: [(nombre: String, peso: Double, z: Double)], recuperacion: Double) -> [Aporte] {
        let total = partes.reduce(0) { $0 + $1.peso }, suma = partes.reduce(0) { $0 + $1.peso * $1.z } / total
        let k = abs(suma) < 1e-6 ? 0 : (recuperacion - normal) / suma
        return partes.map { Aporte(nombre: $0.nombre, peso: $0.peso / total, nivel: Est.normal(1.3 * $0.z + 0.25), puntos: k * $0.peso * $0.z / total) }
    }

    /// Enteros que suman justo lo que se muestra.
    static func enteros(_ q: [Aporte], recuperacion: Double) -> [Int] {
        var r = q.map { Int($0.puntos.rounded()) }
        let resto = Int(recuperacion.rounded()) - Int(normal.rounded()) - r.reduce(0, +)
        if resto != 0, let i = q.indices.max(by: { abs(q[$0].puntos) < abs(q[$1].puntos) }) { r[i] += resto }
        return r
    }
}

// MARK: Estado de los datos

struct DatoEstado: Identifiable {
    enum Estado { case listo, completado, falta }
    var id: String { nombre }
    var nombre: String
    var icono: String
    var estado: Estado
    var detalle: String
    var consejo = ""

    /// Qué hay hoy, qué tuvo que calcular Zenit y qué falta.
    static func lista(_ r: Resultado, _ reg: Registro, _ datos: Datos?, _ sesiones: [Sesion], hoy: Dia, ahora: Double) -> [DatoEstado] {
        guard let d = r.hoy, d.dia == hoy else { return [] }
        let receso = reg.receso(hoy) != nil
        var q: [DatoEstado] = []
        if let n = d.noche {
            q.append(DatoEstado(nombre: "Noche", icono: "moon.fill", estado: n.origen == .salud ? .listo : .completado, detalle: F.duracion(n.minutos) + (n.origen == .salud ? "" : n.origen == .corregido ? ", con tu horario" : ", calculada por Zenit con tu pulso")))
        } else { q.append(DatoEstado(nombre: "Noche", icono: "moon.fill", estado: .falta, detalle: "Sin sueño registrado hoy", consejo: "Duerme con el reloj puesto o anota el horario en Sueño.")) }
        if let h = d.hrv, d.hrvMatinal || d.hrvNoche == true {
            q.append(DatoEstado(nombre: "HRV", icono: "waveform.path.ecg", estado: .listo, detalle: "\(F.n(h.valor)) ms, \(d.hrvMatinal ? "al despertar" : "de la noche")"))
        } else { q.append(DatoEstado(nombre: "HRV", icono: "waveform.path.ecg", estado: .falta, detalle: "Sin lectura de hoy", consejo: "Haz Respirar 1 minuto en el reloj apenas despiertes.")) }
        if let v = d.reposo?.valor {
            q.append(DatoEstado(nombre: "Pulso en reposo", icono: "heart.fill", estado: d.noche == nil ? .listo : .completado, detalle: "\(F.n(v)) lpm" + (d.noche == nil ? "" : ", calculado por Zenit con tu noche")))
        } else if let v = d.reposoPropio {
            q.append(DatoEstado(nombre: "Pulso en reposo", icono: "heart.fill", estado: .completado, detalle: "\(F.n(v)) lpm, calculado por Zenit estando quieto"))
        } else { q.append(DatoEstado(nombre: "Pulso en reposo", icono: "heart.fill", estado: .falta, detalle: "Sin lecturas suficientes hoy", consejo: "Usa el reloj un rato mientras estás quieto.")) }
        let vo2 = datos?.vo2.last(where: { $0.t <= ahora })
        let viejo = vo2.map { ahora - $0.t > 60 * 86400 } ?? true
        q.append(DatoEstado(nombre: "VO₂ máx.", icono: "lungs.fill", estado: viejo ? .falta : .listo, detalle: vo2.map { "\(F.n($0.v, 1)), del \(F.corto(Cal.dia($0.t))) \(Cal.dia($0.t) / 10000)" } ?? "Sin lecturas",
                            consejo: !viejo ? "" : "Solo lo estima el reloj, al caminar al aire libre con él puesto. " + (receso ? "Estás en receso: no lo apures." : "Zenit no puede calcularlo.")))
        let mes = r.dias.suffix(30), puesto = mes.filter { $0.esfuerzo != nil }.count
        q.append(DatoEstado(nombre: "Reloj puesto", icono: "applewatch", estado: puesto * 10 >= mes.count * 6 ? .listo : .falta, detalle: "\(puesto) de los últimos \(mes.count) días", consejo: puesto * 10 >= mes.count * 6 ? "" : "Mientras más días, mejor se calcula todo."))
        if let s = sesiones.last {
            let dias = Int((ahora - s.a) / 86400)
            q.append(DatoEstado(nombre: "Hevy", icono: "dumbbell.fill", estado: dias <= 14 || receso ? .listo : .falta, detalle: "Último entrenamiento el \(F.corto(Cal.dia(s.a)))", consejo: dias <= 14 || receso ? "" : "Si entrenaste después, exporta el archivo de nuevo."))
        }
        return q
    }
}
