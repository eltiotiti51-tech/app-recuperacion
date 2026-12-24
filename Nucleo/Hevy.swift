import Foundation

struct Serie: Codable {
    var ejercicio: String
    var nota: String
    var tipo: String
    var peso: Double?
    var reps: Double
    /// Series raras: se cuentan, pero se muestran para revisar.
    var rara = false

    var calentamiento: Bool { tipo == "warmup" }
    var mancuerna: Bool { Hevy.limpio(ejercicio).contains("(mancuerna") }
    var unBrazo: Bool { let e = Hevy.limpio(ejercicio + " " + nota); return e.contains("un brazo") || e.contains("unilateral") }
    /// En una polea doble se mueve la mitad del peso que marca la máquina.
    var poleaDoble: Bool { Hevy.limpio(nota).contains("polea doble") }
    var corporal: Bool { let e = Hevy.limpio(ejercicio); return e.hasPrefix("dominada") || e.hasPrefix("fondos") || e.hasPrefix("pull up") || e.hasPrefix("chin up") }
}

struct Sesion: Codable, Identifiable {
    var a: Double
    var b: Double
    var titulo: String
    var series: [Serie]
    var id: String { "\(Int(a))" }

    func clave(_ ejercicio: String) -> String { id + "|" + ejercicio }

    /// Peso por repeticiones, sin calentamiento.
    func tonelaje(_ r: Registro) -> Double {
        series.filter { !$0.calentamiento }.reduce(0) { s, x in
            var p = x.peso ?? 0
            if x.poleaDoble { p /= 2 }
            if x.mancuerna, r.mancuernas[clave(x.ejercicio)] == true { p *= 2 }
            return s + p * x.reps
        }
    }

    var seriesUtiles: Int { series.filter { !$0.calentamiento }.count }
    var repsCorporales: Double { series.filter { !$0.calentamiento && $0.corporal }.reduce(0) { $0 + $1.reps } }
}

/// Un ejercicio con mancuernas cuyo peso parece ser de una sola.
struct DudaMancuerna: Identifiable {
    var id: String
    var fecha: Double
    var ejercicio: String
    var peso: Double
    var habitual: Double
}

enum Hevy {
    enum Falla: LocalizedError {
        case noEsHevy, vacio
        var errorDescription: String? {
            switch self {
            case .noEsHevy: return "Este archivo no parece ser la exportación de Hevy."
            case .vacio: return "El archivo no trae entrenamientos."
            }
        }
    }

    static func limpio(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split(separator: " ").joined(separator: " ")
    }

    /// Lee CSV con comillas, comas y saltos de línea dentro de los campos.
    static func filas(_ texto: String) -> [[String]] {
        var r: [[String]] = [], fila: [String] = [], campo = [UInt8](), comillas = false
        let u = Array(texto.utf8)
        var i = 0
        func cerrar() { fila.append(String(decoding: campo, as: UTF8.self)); campo.removeAll(keepingCapacity: true) }
        while i < u.count {
            let c = u[i]
            if comillas {
                if c == 34 {
                    if i + 1 < u.count, u[i + 1] == 34 { campo.append(34); i += 1 } else { comillas = false }
                } else { campo.append(c) }
            } else if c == 34 { comillas = true }
            else if c == 44 { cerrar() }
            else if c == 10 { cerrar(); if fila.count > 1 { r.append(fila) }; fila = [] }
            else if c != 13 { campo.append(c) }
            i += 1
        }
        if !campo.isEmpty || !fila.isEmpty { cerrar(); if fila.count > 1 { r.append(fila) } }
        return r
    }

    private static let mes: [String: Int] = ["ene": 1, "jan": 1, "feb": 2, "mar": 3, "abr": 4, "apr": 4, "may": 5, "jun": 6, "jul": 7,
                                             "ago": 8, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dic": 12, "dec": 12]

    /// "28 nov 2026, 12:53" o "2026-11-28 12:53:00".
    static func fecha(_ s: String) -> Double? {
        let p = s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard p.count >= 5 else { return nil }
        var c = DateComponents()
        if let y = Int(p[0]), y > 1900, let m = Int(p[1]), let d = Int(p[2]) { (c.year, c.month, c.day) = (y, m, d) }
        else if let d = Int(p[0]), let m = mes[String(p[1].prefix(3))], let y = Int(p[2]) { (c.year, c.month, c.day) = (y, m, d) }
        else { return nil }
        guard var h = Int(p[3]), let mi = Int(p[4]) else { return nil }
        if p.last == "pm", h < 12 { h += 12 } else if p.last == "am", h == 12 { h = 0 }
        (c.hour, c.minute) = (h, mi)
        return Cal.c.date(from: c)?.timeIntervalSince1970
    }

    static func leer(_ datos: Data) throws -> [Sesion] {
        var texto = String(decoding: datos, as: UTF8.self)
        if texto.hasPrefix("\u{FEFF}") { texto.removeFirst() }
        let f = filas(texto)
        guard let cab = f.first else { throw Falla.noEsHevy }
        let col = Dictionary(cab.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        guard let ct = col["title"], let ca = col["start_time"], let cb = col["end_time"], let ce = col["exercise_title"],
              let cr = col["reps"], let cs = col["set_type"] else { throw Falla.noEsHevy }
        let libras = col["weight_kg"] == nil
        guard let cp = col["weight_kg"] ?? col["weight_lbs"] else { throw Falla.noEsHevy }
        let cn = col["exercise_notes"]

        var orden: [String] = [], mapa: [String: Sesion] = [:]
        for x in f.dropFirst() where x.count >= cab.count {
            guard let a = fecha(x[ca]), let b = fecha(x[cb]), b >= a else { continue }
            let k = x[ca] + x[ct]
            if mapa[k] == nil { orden.append(k); mapa[k] = Sesion(a: a, b: b, titulo: x[ct], series: []) }
            let ejercicio = x[ce].split(separator: " ").joined(separator: " ")
            mapa[k]!.series.append(Serie(ejercicio: ejercicio, nota: cn.map { x[$0] } ?? "", tipo: x[cs],
                                         peso: Double(x[cp]).map { libras ? $0 * 0.45359237 : $0 }, reps: Double(x[cr]) ?? 0))
        }
        guard !orden.isEmpty else { throw Falla.vacio }
        var r = orden.map { mapa[$0]! }.sorted { $0.a < $1.a }
        for i in r.indices {
            let porEj = Dictionary(grouping: r[i].series.filter { $0.tipo == "normal" }.compactMap { s in s.peso.map { (s.ejercicio, $0) } }) { $0.0 }
            for j in r[i].series.indices where r[i].series[j].tipo == "normal" {
                let s = r[i].series[j], m = Est.mediana(porEj[s.ejercicio]?.map(\.1) ?? [])
                r[i].series[j].rara = s.reps > 40 || (m > 0 && (s.peso ?? m) < 0.4 * m)
            }
        }
        return r
    }

    /// Compara con las últimas sesiones del mismo ejercicio: cerca de la mitad sugiere una sola mancuerna.
    static func dudas(_ sesiones: [Sesion], _ registro: Registro) -> [DudaMancuerna] {
        var maximos: [String: [(s: Sesion, p: Double)]] = [:]
        for s in sesiones {
            for (e, x) in Dictionary(grouping: s.series.filter { $0.mancuerna && !$0.unBrazo && !$0.calentamiento && ($0.peso ?? 0) > 0 }, by: \.ejercicio) {
                maximos[e, default: []].append((s, Est.mediana(x.compactMap(\.peso))))
            }
        }
        var r: [DudaMancuerna] = []
        for (e, x) in maximos where x.count >= 4 {
            let habitual = Est.mediana(x.suffix(5).map(\.p))
            for (s, p) in x.dropLast(3) where p < 0.62 * habitual && p > 0.3 * habitual && registro.mancuernas[s.clave(e)] == nil {
                r.append(DudaMancuerna(id: s.clave(e), fecha: s.a, ejercicio: e, peso: p, habitual: habitual))
            }
        }
        return r.sorted { $0.fecha < $1.fecha }
    }

    /// Sesión anterior con el mismo nombre o, si no hay, con la mitad de los ejercicios iguales.
    static func anterior(_ s: Sesion, _ todas: [Sesion]) -> Sesion? {
        let previas = todas.filter { $0.a < s.a && $0.seriesUtiles > 0 }
        let e = Set(s.series.map(\.ejercicio))
        return previas.last { p in
            let q = Set(p.series.map(\.ejercicio))
            return Double(e.intersection(q).count) >= 0.5 * Double(min(e.count, q.count))
        } ?? previas.last { $0.titulo == s.titulo }
    }
}
