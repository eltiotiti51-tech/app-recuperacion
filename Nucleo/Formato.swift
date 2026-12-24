import Foundation

/// Números y horas como se escriben en Chile.
enum F {
    static func n(_ x: Double, _ dec: Int = 0) -> String {
        let s = String(format: "%.\(dec)f", x).replacingOccurrences(of: ".", with: ",")
        return s.hasPrefix("-") ? (Double(s.dropFirst().replacingOccurrences(of: ",", with: ".")) == 0 ? String(s.dropFirst()) : "−" + s.dropFirst()) : s
    }

    static func signo(_ x: Double, _ dec: Int = 0) -> String {
        let s = n(x, dec)
        return s.hasPrefix("−") || x <= 0 || Double(s.replacingOccurrences(of: ",", with: ".")) == 0 ? s : "+" + s
    }

    static func miles(_ x: Double) -> String {
        var s = String(Int(x.rounded())), r = ""
        while s.count > 3 { r = "." + s.suffix(3) + r; s = String(s.dropLast(3)) }
        return s + r
    }

    static func duracion(_ minutos: Double) -> String {
        let m = Int(minutos.rounded())
        return m < 60 ? "\(m) min" : m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
    }

    static func hora(_ t: Double) -> String {
        let x = Cal.c.dateComponents([.hour, .minute], from: Date(timeIntervalSince1970: t))
        return String(format: "%02d:%02d", x.hour!, x.minute!)
    }

    /// Hora a partir de minutos contados desde las 18:00.
    static func horaNoche(_ m: Double) -> String {
        let x = ((Int((m / 15).rounded()) * 15 + 18 * 60) % 1440 + 1440) % 1440
        return String(format: "%02d:%02d", x / 60, x % 60)
    }

    static let meses = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
    static let semana = ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"]

    static func diaSemana(_ d: Dia) -> Int { Cal.c.component(.weekday, from: Date(timeIntervalSince1970: Cal.inicio(d) + 43200)) - 1 }
    static func largo(_ d: Dia) -> String { "\(semana[diaSemana(d)]) \(d % 100) de \(meses[d / 100 % 100 - 1])" }
    static func corto(_ d: Dia) -> String { "\(d % 100) \(meses[d / 100 % 100 - 1].prefix(3))" }
    static func letra(_ d: Dia) -> String { ["D", "L", "M", "M", "J", "V", "S"][diaSemana(d)] }
}
