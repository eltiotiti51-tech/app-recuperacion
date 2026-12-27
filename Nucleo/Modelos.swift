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
    var km: Double?
    /// Con qué se grabó: Apple Watch, Strava, Hevy.
    var origen: String?
    /// Siguió abierto después de terminar y el final ya está corregido.
    var abierto: Bool?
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
    /// Pulso en reposo de 2 minutos, medido con el botón de la app del reloj.
    var medidas: [Muestra] = []
    /// Tragos y cafeína anotados en Salud, por ejemplo desde el reloj.
    var tragos: [Muestra] = []
    var cafeina: [Muestra] = []

    mutating func ordenar() {
        for k in [\Datos.pulso, \.reposo, \.respiracion, \.vo2, \.masaMagra, \.peso, \.medidas] { self[keyPath: k].sort { $0.t < $1.t } }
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
    /// Cuántos tragos. Los días antiguos solo tienen sí o no.
    var tragos: Int?
    /// Hora de la última taza, en minutos desde la medianoche de ese día.
    var ultimaTaza: Int?
    var reloj: DelReloj?

    /// `alcohol` queda siempre de acuerdo con los tragos.
    mutating func anotar(tragos n: Int) {
        tragos = max(0, n)
        alcohol = n > 0
    }

    func anotado(_ h: Habito) -> Bool {
        switch h {
        case .alcohol: return alcohol != nil
        case .salida: return salida != nil
        case .cafeina: return cafeina != nil
        case .pantalla: return pantalla != nil
        case .creatina: return creatina != nil
        case .suplementos: return suplementos != nil
        }
    }

    /// Lo que se toma sigue pendiente hasta que se marca que sí.
    func falta(_ h: Habito) -> Bool {
        switch h {
        case .creatina: return creatina != true
        case .suplementos: return suplementos != true
        default: return !anotado(h)
        }
    }
}

enum Habito: String, Codable, CaseIterable, Identifiable {
    case alcohol, salida, cafeina, pantalla, creatina, suplementos
    /// `salida` ya no se anota: la hora de dormir sale del reloj. Se conserva para leer diarios antiguos.
    static let allCases: [Habito] = [.alcohol, .cafeina, .pantalla, .creatina, .suplementos]
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .alcohol: return "Alcohol"
        case .salida: return "Salida de noche"
        case .cafeina: return "Cafeína"
        case .pantalla: return "Celular en la cama"
        case .creatina: return "Creatina"
        case .suplementos: return "Suplementos"
        }
    }
    var detalle: String {
        switch self {
        case .alcohol: return "Tragos"
        case .salida: return "Después de las 02:00"
        case .cafeina: return "Tazas"
        case .pantalla: return "Minutos antes de dormir"
        case .creatina: return "Dosis del día"
        case .suplementos: return "Los de siempre"
        }
    }
    var recordatorio: (titulo: String, texto: String) {
        switch self {
        case .alcohol: return ("¿Tomaste alcohol hoy?", "Anota cuántos tragos en tu diario.")
        case .salida: return ("¿Saliste anoche?", "Anótalo en el Diario, en el día de ayer.")
        case .cafeina: return ("¿Cuántas tazas llevas hoy?", "Anótalas en tu diario, con la hora de la última.")
        case .pantalla: return ("¿Usaste el celular en la cama anoche?", "Anota los minutos en el Diario, en el día de ayer.")
        case .creatina: return ("Te falta la creatina", "Tómala y márcala en tu diario.")
        case .suplementos: return ("Te faltan los suplementos", "Tómalos y márcalos en tu diario.")
        }
    }
    /// Pasa de noche: al día siguiente se anota en el día anterior.
    var deAnoche: Bool { self == .salida || self == .pantalla }
    /// Hora que se propone al encender el recordatorio, en minutos.
    var horaInicial: Int { [.cafeina: 20, .creatina: 13, .suplementos: 13, .salida: 13, .pantalla: 11][self, default: 21] * 60 }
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

/// Lo que la persona recuerda de un rato de la noche.
struct Despertar: Codable, Equatable, Identifiable {
    enum Respuesta: String, Codable { case si, no, nose }
    var id: Double { t }
    var t: Double
    var respuesta: Respuesta
    /// Cuánto estuvo despierto, más o menos.
    var minutos: Int?
    /// Zenit no lo había marcado.
    var agregado = false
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
    var despertares: [Dia: [Despertar]]?
    var recesos: [Receso]?
    var notas: [Nota]?
    /// Si las notas acompañan las preguntas al coach.
    var notasAlCoach: Bool?

    /// Hábitos que la persona no quiere seguir.
    var apagados: [Habito]?
    /// Minutos desde la medianoche en que se recuerda cada hábito.
    var recordatorios: [String: Int]?

    var seguidos: [Habito] { Habito.allCases.filter { !(apagados ?? []).contains($0) } }
    /// El alcohol se anota solo cuando hay: no cuenta como pendiente.
    var porAnotar: [Habito] { seguidos.filter { $0 != .alcohol } }
    func anotados(_ d: Dia) -> Int { porAnotar.filter { habitos[d]?.anotado($0) ?? false }.count }

    /// Desde que se usa el diario, un día sin alcohol anotado es un día sin alcohol. De antes no se sabe.
    func tomo(_ d: Dia) -> Bool? {
        if let v = habitos[d]?.alcohol { return v }
        guard let primero = habitos.keys.min() else { return nil }
        return d >= primero ? false : nil
    }
    /// Si a esta altura del día queda algo por anotar.
    func pendiente(_ d: Dia) -> Bool { porAnotar.contains { !(habitos[$0.deAnoche ? Cal.sumar(d, -1) : d]?.anotado($0) ?? false) } }
    func completo(_ d: Dia) -> Bool { anotados(d) == porAnotar.count }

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
    var inquietos: [Rato]?
    var suficiencia: Double { min(1, minutos / max(1, necesidad)) }
}

struct PuntoEstres: Codable {
    enum Tipo: String, Codable { case quieto, movimiento, sinReloj, durmiendo }
    var t: Double
    var tipo: Tipo
    var valor: Double?
}

struct Actividad: Codable, Identifiable, Hashable {
    var id: Double { a }
    var a: Double
    var b: Double
    var nombre: String
    var esfuerzo: Double
    var pulso: Double?
    var estimado: Bool
    var fuerza: Bool
    var tonelaje: Double?
    // Opcionales, para seguir leyendo lo guardado por versiones anteriores.
    var zonas: [Double]?
    var km: Double?
    var origen: String?
    var abierto: Bool?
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
    /// Medición de 2 minutos del reloj, solo informativa.
    var medida: Metrica?
    var horaMedida: Double?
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
    /// Pulso en reposo calculado por Zenit cuando Salud no lo hizo.
    var reposoPropio: Double?
    var aportes: [Aporte]?
    /// Noches que faltan para que el pulso en reposo cuente.
    var pulsoFaltan: Int?
    var estresMedio: Double?
    /// Minutos quieto en estrés bajo, medio y alto.
    var estresMinutos: [Double]?
    /// Promedio de cada hora, de 0 a 23.
    var estresHoras: [Double?]?
    var signos: [Signo]?
    /// Motivo del receso deportivo; vacío si no se anotó, nil si no hay receso.
    var receso: String?
    var deuda: Double?
    var nochesDeuda = 0
    var saldo: Double?
    /// Pulso recibido desde las 21:00, solo cuando hoy no se encontró la noche.
    var lecturas: Int?
    var ultimaLectura: Double?
    var meta: Rango?

    /// Dos o más signos hacia el lado del cansancio.
    var signosAlerta: Bool { (signos ?? []).filter(\.cansancio).count >= 2 }
    var estresProvisorio: Bool { estresBase && (estresDias ?? 0) < Motor.diasEstres }
    var ultimoEstres: PuntoEstres? { estres.last { $0.valor != nil } }
}

/// Las marcas de la noche contra lo que la persona recuerda.
struct Aciertos: Codable, Equatable {
    var si = 0
    var no = 0
    var perdidos = 0
    var noches = 0
    var ajustado = false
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
    /// Latidos que tiene que subir el pulso para marcar un rato.
    var subida: Double?
    var aciertos: Aciertos?

    var hoy: ResumenDia? { dias.last }
}

struct Factor: Codable, Identifiable {
    var id: String { nombre }
    var nombre: String
    var detalle: String
    var anos: Double
    var valor: Double?
    var fecha: Double?
    /// Años antes de descontar lo que el dato tiene de incierto.
    var bruto: Double?
}

struct EdadCorporal: Codable {
    var real: Double
    var estimada: Double
    var ritmo: Double?
    var factores: [Factor]
    var faltan: [String]
    /// Márgenes: dos de cada tres veces el valor real cae adentro.
    var bajo: Double?
    var alto: Double?
    var fuera: [Factor]?
    /// El ritmo se detiene durante un receso.
    var pausa: Bool?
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
