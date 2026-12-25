import Foundation

// MARK: Datos de entrada

struct Muestra: Codable { var t: Double; var v: Double }
struct Tramo: Codable { var a: Double; var b: Double; var v: Double }
struct LecturaHRV: Codable { var t: Double; var sdnn: Double; var rmssd: Double? }

struct Entreno: Codable {
    var a: Double
    var b: Double
    var nombre: String
    var fuerza: Bool
}

struct Datos {
    var pulso: [Muestra] = []
    var hrv: [LecturaHRV] = []
    var reposo: [Muestra] = []
    var respiracion: [Muestra] = []
    var vo2: [Muestra] = []
    var masaMagra: [Muestra] = []
    var peso: [Muestra] = []
    var altura: Double?
    var pasos: [Tramo] = []
    var energia: [Tramo] = []
    var sueno: [Tramo] = []
    var entrenos: [Entreno] = []
    /// Sesiones de Respirar o Reflexionar.
    var atencion: [Tramo] = []

    mutating func ordenar() {
        for k in [\Datos.pulso, \.reposo, \.respiracion, \.vo2, \.masaMagra, \.peso] { self[keyPath: k].sort { $0.t < $1.t } }
        for k in [\Datos.pasos, \.energia, \.sueno, \.atencion] { self[keyPath: k].sort { $0.a < $1.a } }
        hrv.sort { $0.t < $1.t }
        entrenos.sort { $0.a < $1.a }
    }
}

/// Lo que anota la persona. Se guarda en el teléfono.
struct Habitos: Codable, Equatable {
    var alcohol: Bool?
    var salida: Bool?
    var cafeina: Int?
    var pantalla: Int?
    var creatina: Bool?
    var suplementos: Bool?

    var anotados: Int {
        [alcohol != nil, salida != nil, cafeina != nil, pantalla != nil, creatina != nil, suplementos != nil].filter { $0 }.count
    }
}

struct Horario: Codable, Equatable { var a: Double; var b: Double }

struct Metas: Codable, Equatable {
    var dormir = 5
    var pantalla = 4
    var entrenar = 4
    var creatina = 7
}

/// Tiempo sin entrenar, por ejemplo por una lesión.
struct Receso: Codable, Equatable {
    var desde: Dia
    /// Último día del receso; nil mientras no se sepa.
    var hasta: Dia?
    var motivo = ""
    func incluye(_ d: Dia) -> Bool { d >= desde && hasta.map { d <= $0 } ?? true }
}

/// Algo que la persona quiere que la app sepa de ella.
struct Nota: Codable, Equatable, Identifiable {
    var id = UUID()
    var dia: Dia
    var texto: String
}

struct Registro: Codable {
    var habitos: [Dia: Habitos] = [:]
    var horarios: [Dia: Horario] = [:]
    var siestas: [Dia: Int] = [:]
    var metas = Metas()
    var nacimiento: Double?
    var pulsoMaximo: Int?
    /// Sesiones donde se confirmó si el peso anotado era de una sola mancuerna.
    var mancuernas: [String: Bool] = [:]
    // Opcionales, para seguir leyendo los archivos y respaldos anteriores.
    var recesos: [Receso]?
    var notas: [Nota]?
    /// Si las notas acompañan las preguntas al coach.
    var notasAlCoach: Bool?

    func receso(_ d: Dia) -> Receso? { recesos?.last { $0.incluye(d) } }
}

// MARK: Resultados

struct Rango: Codable { var bajo: Double; var alto: Double }

struct Metrica: Codable {
    var valor: Double
    var rango: Rango?
    /// Desviaciones estándar respecto de lo habitual.
    var z: Double?
}

struct Noche: Codable {
    enum Origen: String, Codable { case detectado, salud, corregido }
    var a: Double
    var b: Double
    /// Ratos despierto dentro de la noche.
    var despierto: [Horario]
    var origen: Origen
    var minutos: Double
    var eficiencia: Double
    var necesidad: Double = 480
    var regularidad: Double?
    var variacion: Double?
    var puntaje: Double = 0
    var estres: Double?
    var pulsoMedio: Double?
    var suficiencia: Double { min(1, minutos / max(1, necesidad)) }
}

struct PuntoEstres: Codable {
    enum Tipo: String, Codable { case quieto, movimiento, sinReloj, durmiendo }
    var t: Double
    var tipo: Tipo
    var valor: Double?
}

struct Actividad: Codable, Identifiable {
    var id: Double { a }
    var a: Double
    var b: Double
    var nombre: String
    var esfuerzo: Double
    var pulso: Double?
    var estimado: Bool
    var fuerza: Bool
    var tonelaje: Double?
}

struct ResumenDia: Codable, Identifiable {
    var id: Dia { dia }
    var dia: Dia
    var noche: Noche?
    var hrv: Metrica?
    var hrvMatinal = false
    var horaHRV: Double?
    /// La HRV salió de varias lecturas de esta misma noche.
    var hrvNoche: Bool?
    /// Lectura de Respirar que se midió hoy, pero no entró al puntaje.
    var respiro: Double?
    var horaRespiro: Double?
    /// Mañanas juntadas para comparar; nil si la de hoy se descartó por apartarse mucho.
    var mananas: Int?
    var reposo: Metrica?
    var respiracion: Metrica?
    var recuperacion: Double?
    var calibrando = true
    var diasBase = 0
    var esfuerzo: Double?
    var zonas: [Double] = [0, 0, 0, 0, 0]
    var pasos: Double = 0
    var energia: Double = 0
    var minutosFuerza: Double = 0
    var actividades: [Actividad] = []
    var estres: [PuntoEstres] = []
    var estresBase = false
    /// Días de pulso en reposo con que se comparó el estrés.
    var estresDias: Int?
    var estresMedio: Double?
    /// Motivo del receso deportivo; vacío si no se anotó, nil si no hay receso.
    var receso: String?
    var deuda: Double?
    var nochesDeuda = 0
    var saldo: Double?
    /// Pulso recibido desde las 21:00, solo cuando hoy no se encontró la noche.
    var lecturas: Int?
    var ultimaLectura: Double?
    var meta: Rango?

    var estresProvisorio: Bool { estresBase && (estresDias ?? 0) < Motor.diasEstres }
    var ultimoEstres: PuntoEstres? { estres.last { $0.valor != nil } }
}

struct Resultado: Codable {
    var calculado: Double = 0
    var pulsoMaximo: Double = 190
    var ayer: Double? { dias.dropLast().last?.recuperacion }
    var promedio: Double? { media { $0.recuperacion } }
    /// Promedio de los últimos 30 días con dato, sin contar hoy.
    func media(_ f: (ResumenDia) -> Double?) -> Double? {
        let v = dias.dropLast().compactMap(f).suffix(30)
        return v.count < 5 ? nil : v.reduce(0, +) / Double(v.count)
    }
    var dias: [ResumenDia] = []
    var rangoRecuperacion: Rango?
    var habitualDespertar: Double?
    var dormirCerca: Double?
    var necesidadHoy: Double = 480
    var edad: EdadCorporal?
    var vo2: Double?
    var vo2Cambio: Double?

    var hoy: ResumenDia? { dias.last }
}

struct Factor: Codable, Identifiable {
    var id: String { nombre }
    var nombre: String
    var detalle: String
    var anos: Double
}

struct EdadCorporal: Codable {
    var real: Double
    var estimada: Double
    var ritmo: Double?
    var factores: [Factor]
    var faltan: [String]
}

// MARK: Fechas

/// Día como número: 20261224.
typealias Dia = Int

enum Cal {
    static var c: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }()

    static func dia(_ t: Double) -> Dia {
        let x = c.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: t))
        return x.year! * 10000 + x.month! * 100 + x.day!
    }

    static func inicio(_ d: Dia) -> Double {
        c.date(from: DateComponents(year: d / 10000, month: d / 100 % 100, day: d % 100))!.timeIntervalSince1970
    }

    static func sumar(_ d: Dia, _ n: Int) -> Dia {
        dia(inicio(d) + Double(n) * 86400 + 43200)
    }

    /// Lunes de la semana de ese día.
    static func lunes(_ d: Dia) -> Dia {
        let w = c.component(.weekday, from: Date(timeIntervalSince1970: inicio(d) + 43200))
        return sumar(d, -((w + 5) % 7))
    }

    /// Minutos desde las 18:00 del día anterior: sirve para comparar horas de dormir.
    static func minutosNoche(_ t: Double, _ d: Dia) -> Double { (t - inicio(d)) / 60 + 360 }
}

// MARK: Estadística

enum Est {
    static func media(_ x: [Double]) -> Double { x.isEmpty ? 0 : x.reduce(0, +) / Double(x.count) }

    static func desv(_ x: [Double]) -> Double {
        guard x.count > 1 else { return 0 }
        let m = media(x)
        return (x.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(x.count - 1)).squareRoot()
    }

    static func percentil(_ x: [Double], _ p: Double) -> Double {
        guard !x.isEmpty else { return 0 }
        let s = x.sorted(), i = p * Double(s.count - 1), k = Int(i)
        return k + 1 < s.count ? s[k] + (s[k + 1] - s[k]) * (i - Double(k)) : s[k]
    }

    static func mediana(_ x: [Double]) -> Double { percentil(x, 0.5) }

    /// Probabilidad acumulada de la normal.
    static func normal(_ z: Double) -> Double { 0.5 * erfc(-z / 2.0.squareRoot()) }
}

extension Comparable {
    func entre(_ a: Self, _ b: Self) -> Self { min(max(self, a), b) }
}

extension Array {
    /// Primer índice cuyo valor no es menor que `x`, en una lista ordenada.
    func desde(_ x: Double, _ k: (Element) -> Double) -> Int {
        var a = 0, b = count
        while a < b {
            let m = (a + b) / 2
            if k(self[m]) < x { a = m + 1 } else { b = m }
        }
        return a
    }

    func corte(_ a: Double, _ b: Double, _ k: (Element) -> Double) -> ArraySlice<Element> {
        let i = desde(a, k), j = desde(b, k)
        return self[i..<Swift.max(i, j)]
    }
}
