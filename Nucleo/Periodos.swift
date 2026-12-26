import Foundation

/// Lo mínimo de un día para mirar el esfuerzo hacia atrás.
struct DiaCarga: Identifiable {
    var id: Dia { dia }
    var dia: Dia
    var esfuerzo: Double?
    var actividades: [Actividad]
}

enum Periodo: String, CaseIterable, Identifiable {
    case dia, semana, mes, semestre, ano
    var id: String { rawValue }

    var letra: String {
        switch self {
        case .dia: return "D"
        case .semana: return "S"
        case .mes: return "M"
        case .semestre: return "6M"
        case .ano: return "A"
        }
    }

    var nombre: String {
        switch self {
        case .dia: return "Día"
        case .semana: return "Semana"
        case .mes: return "Mes"
        case .semestre: return "Seis meses"
        case .ano: return "Año"
        }
    }

    /// Primer día del mes que está `n` meses después del de `d`.
    static func mes(_ d: Dia, _ n: Int = 0) -> Dia {
        let t = d / 10000 * 12 + d / 100 % 100 - 1 + n
        return t / 12 * 10000 + (t % 12 + 1) * 100 + 1
    }

    /// Primer y último día del período que está `atras` lugares antes del actual.
    func tramo(_ atras: Int, hoy: Dia) -> (a: Dia, b: Dia) {
        func meses(_ n: Int) -> (a: Dia, b: Dia) {
            (Periodo.mes(hoy, -atras * n - n + 1), Cal.sumar(Periodo.mes(hoy, -atras * n + 1), -1))
        }
        switch self {
        case .dia: let d = Cal.sumar(hoy, -atras); return (d, d)
        case .semana: let a = Cal.sumar(Cal.lunes(hoy), -7 * atras); return (a, Cal.sumar(a, 6))
        case .mes: return meses(1)
        case .semestre: return meses(6)
        case .ano: return meses(12)
        }
    }

    /// Cómo se nombra el período anterior en una comparación.
    func anterior(_ atras: Int, hoy: Dia) -> String {
        switch self {
        case .dia: return "el día anterior"
        case .semana: return "la semana anterior"
        case .mes: return "en " + F.meses[tramo(atras + 1, hoy: hoy).a / 100 % 100 - 1]
        case .semestre: return "en los seis meses anteriores"
        case .ano: return "en los 12 meses anteriores"
        }
    }
}

/// Una barra del gráfico: un día, una semana o un mes.
struct Casilla: Identifiable {
    var id: Dia { a }
    var a: Dia
    var b: Dia
    var valor: Double?
    /// Vacía cuando no lleva texto debajo.
    var etiqueta: String
}

struct Balance {
    var a: Dia
    var b: Dia
    var casillas: [Casilla]
    /// Promedio de los días con datos.
    var promedio: Double?
    /// Del más nuevo al más antiguo.
    var entrenamientos: [Actividad]
    var minutos: Double
    var tonelaje: Double
    var km: Double
    var zonas: [Double]

    init(_ p: Periodo, _ atras: Int, hoy: Dia, _ dias: [DiaCarga]) {
        let (a, b) = p.tramo(atras, hoy: hoy)
        self.init(a, b, dias)
        let porDia = Dictionary(dias.filter { $0.dia >= a && $0.dia <= b }.map { ($0.dia, $0.esfuerzo) }, uniquingKeysWith: { _, y in y })
        func valor(_ x: Dia, _ y: Dia) -> Double? {
            var v: [Double] = [], d = x
            while d <= y { if let e = porDia[d] ?? nil { v.append(e) }; d = Cal.sumar(d, 1) }
            return v.isEmpty ? nil : Est.media(v)
        }
        var d = a, mesVisto = 0
        while d <= b {
            let mes = d / 100 % 100, fin: Dia, texto: String
            switch p {
            case .dia, .semana: (fin, texto) = (d, F.letra(d))
            case .mes: (fin, texto) = (d, (d % 100) % 7 == 1 ? "\(d % 100)" : "")
            case .semestre: (fin, texto) = (min(b, Cal.sumar(Cal.lunes(d), 6)), mes == mesVisto ? "" : String(F.meses[mes - 1].prefix(3)))
            case .ano: (fin, texto) = (Cal.sumar(Periodo.mes(d, 1), -1), String(F.meses[mes - 1].prefix(3)))
            }
            mesVisto = mes
            casillas.append(Casilla(a: d, b: fin, valor: valor(d, fin), etiqueta: texto))
            d = Cal.sumar(fin, 1)
        }
    }

    /// Solo las sumas, sin barras.
    init(_ a: Dia, _ b: Dia, _ dias: [DiaCarga]) {
        let q = dias.filter { $0.dia >= a && $0.dia <= b }, e = q.compactMap(\.esfuerzo)
        (self.a, self.b, casillas) = (a, b, [])
        promedio = e.isEmpty ? nil : Est.media(e)
        entrenamientos = q.flatMap(\.actividades).sorted { $0.a > $1.a }
        minutos = entrenamientos.reduce(0) { $0 + ($1.b - $1.a) / 60 }
        tonelaje = entrenamientos.reduce(0) { $0 + ($1.tonelaje ?? 0) }
        km = entrenamientos.reduce(0) { $0 + ($1.km ?? 0) }
        zonas = entrenamientos.compactMap(\.zonas).reduce([0, 0, 0, 0, 0]) { zip($0, $1).map(+) }
    }

    /// Cambio claro contra el período anterior. Si el actual va en curso, compara la misma cantidad de días.
    static func tendencia(_ p: Periodo, _ atras: Int, hoy: Dia, _ dias: [DiaCarga], _ reg: Registro) -> (sube: Bool, texto: String)? {
        let x = p.tramo(atras, hoy: hoy), y = p.tramo(atras + 1, hoy: hoy)
        var hasta = y.b
        if x.b > hoy {
            let van = Int(((Cal.inicio(hoy) - Cal.inicio(x.a)) / 86400).rounded())
            hasta = min(y.b, Cal.sumar(y.a, van))
        }
        // En un receso entrenar menos es lo que corresponde.
        var d = y.a
        while d <= min(x.b, hoy) { if reg.receso(d) != nil { return nil }; d = Cal.sumar(d, 1) }
        let ahora = Balance(x.a, min(x.b, hoy), dias), antes = Balance(y.a, hasta, dias)
        guard ahora.entrenamientos.count >= 2, antes.entrenamientos.count >= 2 else { return nil }
        let cambio = ahora.minutos - antes.minutos
        guard abs(cambio) >= 30, abs(cambio) >= 0.2 * antes.minutos else { return nil }
        let sube = cambio > 0
        let z = zip(ahora.zonas, antes.zonas).map { sube ? $0 - $1 : $1 - $0 }
        let i = z.indices.max { z[$0] < z[$1] }!
        return (sube, "Entrenaste \(F.duracion(abs(cambio))) \(sube ? "más" : "menos") que \(p.anterior(atras, hoy: hoy))\(x.b > hoy ? " a esta altura" : "")" + (z[i] >= 15 ? ", sobre todo en zona \(i + 1)." : "."))
    }
}

extension F {
    /// "23 a 29 nov 2026", "Noviembre de 2026", "jul a dic 2026".
    static func rango(_ a: Dia, _ b: Dia) -> String {
        func mes(_ d: Dia) -> String { String(meses[d / 100 % 100 - 1].prefix(3)) }
        let (x, y) = (a / 10000, b / 10000)
        if a == b { return "\(a % 100) \(mes(a)) \(x)" }
        if a % 100 == 1, Cal.sumar(b, 1) % 100 == 1 {
            if a / 100 == b / 100 { return "\(meses[a / 100 % 100 - 1].capitalized) de \(x)" }
            return x == y ? "\(mes(a)) a \(mes(b)) \(y)" : "\(mes(a)) \(x) a \(mes(b)) \(y)"
        }
        if a / 100 == b / 100 { return "\(a % 100) a \(b % 100) \(mes(b)) \(y)" }
        return x == y ? "\(a % 100) \(mes(a)) a \(b % 100) \(mes(b)) \(y)" : "\(a % 100) \(mes(a)) \(x) a \(b % 100) \(mes(b)) \(y)"
    }

    /// "1:23:20" o "42:05".
    static func reloj(_ segundos: Double) -> String {
        let s = Int(segundos.rounded())
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }

    /// "1 h 12" cabe en una columna angosta.
    static func breve(_ minutos: Double) -> String {
        let m = Int(minutos.rounded())
        return m < 60 ? "\(m) min" : String(format: "%d h %02d", m / 60, m % 60)
    }
}

extension Motor {
    /// Pulsaciones de una zona: la última no tiene tope.
    static func limites(_ zona: Int, _ maximo: Double) -> (bajo: Int, alto: Int?) {
        func piso(_ z: Int) -> Int { Int((maximo * (0.4 + 0.1 * Double(z)) - 1e-6).rounded(.up)) }
        return (piso(zona), zona == 5 ? nil : piso(zona + 1) - 1)
    }
}
