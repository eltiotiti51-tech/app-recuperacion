import Foundation

struct Impacto: Identifiable {
    var id: String { nombre }
    var nombre: String
    var diferencia: Double
    var con: Int
    var claro: Bool
    /// Sale del reloj, sin anotar nada.
    var solo = false
}

struct Pendiente: Identifiable {
    var id: String { nombre }
    var nombre: String
    var con: Int
    var sin: Int
}

struct GrupoTragos: Identifiable {
    var id: String { nombre }
    var nombre: String
    var noches: Int
    /// Cambio contra las noches sin alcohol. Nulo si faltan noches.
    var diferencia: Double?
    var pulso: Double?
    var hrv: Double?
    var sueno: Double?
}

struct ImpactoTragos {
    var sin: Int
    var grupos: [GrupoTragos]
    var listos: [GrupoTragos] { grupos.filter { $0.diferencia != nil } }
    var tope: Double { max(25, listos.map { abs($0.diferencia ?? 0) }.max() ?? 0) }
    /// Solo lo afirma si cada grupo amanece peor que el anterior.
    var titular: String {
        let d = listos.compactMap(\.diferencia)
        if d.isEmpty { return "Todavía faltan noches para comparar." }
        if d.count > 1, d[0] < 0, zip(d, d.dropFirst()).allSatisfy({ $1 <= $0 - 2 }) { return "Mientras más tragos, peor amaneces." }
        return "Así amaneces después de tomar."
    }
}

struct Avance: Identifiable {
    var id: String
    var nombre: String
    var hecho: Int
    var meta: Int
    var unidad: String
}

enum Diario {
    static let minimo = 5

    private static let pruebas: [(Habito, String, (Habitos) -> Bool?)] = [
        (.pantalla, "Celular en la cama, más de 30 min", { h in h.pantalla.map { $0 > 30 } }),
        (.creatina, "Creatina", { $0.creatina }),
        (.suplementos, "Suplementos", { $0.suplementos })
    ]

    /// Compara la recuperación del día siguiente, con y sin cada hábito, en 90 días.
    static func impacto(_ r: Resultado, _ reg: Registro) -> (listos: [Impacto], faltan: [Pendiente]) {
        let dias = Dictionary(r.dias.suffix(90).map { ($0.dia, $0) }, uniquingKeysWith: { a, _ in a })
        var listos: [Impacto] = [], faltan: [Pendiente] = []
        func evaluar(_ nombre: String, _ pares: [(Bool, Double)], solo: Bool = false) {
            let c = pares.filter(\.0).map(\.1), s = pares.filter { !$0.0 }.map(\.1)
            guard c.count >= minimo, s.count >= minimo else {
                faltan.append(Pendiente(nombre: nombre, con: c.count, sin: s.count))
                return
            }
            let d = Est.media(c) - Est.media(s)
            let error = (pow(Est.desv(c), 2) / Double(c.count) + pow(Est.desv(s), 2) / Double(s.count)).squareRoot()
            listos.append(Impacto(nombre: nombre, diferencia: d, con: c.count, claro: abs(d) > 1.3 * error && abs(d) >= 1, solo: solo))
        }
        evaluar("Dormir 7 h o más", dias.values.compactMap { d in
            guard let n = d.noche, let x = d.recuperacion else { return nil }
            return (n.minutos >= 420, x)
        }, solo: true)
        evaluar(dormirTarde, dias.values.compactMap { d in
            guard let n = d.noche, let x = d.recuperacion else { return nil }
            return (n.a >= Cal.inicio(d.dia) + 7200, x)
        }, solo: true)
        if reg.seguidos.contains(.cafeina) {
            let habitual = habitualDormirse(Array(dias.values))
            evaluar(cafeCerca, reg.habitos.compactMap { d, h in
                guard let v = tomoTarde(h, habitual: habitual), let x = dias[Cal.sumar(d, 1)]?.recuperacion else { return nil }
                return (v, x)
            })
        }
        if reg.seguidos.contains(.alcohol) {
            evaluar("Alcohol", dias.values.compactMap { d in
                guard let v = reg.tomo(Cal.sumar(d.dia, -1)), let x = d.recuperacion else { return nil }
                return (v, x)
            })
        }
        for (h, nombre, f) in pruebas where reg.seguidos.contains(h) {
            evaluar(nombre, reg.habitos.compactMap { d, h in
                guard let v = f(h), let x = dias[Cal.sumar(d, 1)]?.recuperacion else { return nil }
                return (v, x)
            })
        }
        return (listos.sorted { $0.diferencia > $1.diferencia }, faltan)
    }

    static let gruposTragos: [(nombre: String, rango: ClosedRange<Int>)] = [("1 o 2 tragos", 1...2), ("3 o 4 tragos", 3...4), ("5 o más", 5...99)]

    /// Cómo amanece después de tomar poco o mucho, contra sus noches sin alcohol, en 90 días.
    static func tragos(_ r: Resultado, _ reg: Registro) -> ImpactoTragos? {
        guard reg.seguidos.contains(.alcohol), reg.habitos.values.contains(where: { ($0.tragos ?? 0) > 0 }) else { return nil }
        let dias = Dictionary(r.dias.suffix(90).map { ($0.dia, $0) }, uniquingKeysWith: { a, _ in a })
        // La HRV de Respirar y la de la noche no se mezclan: se usa la que más se repite.
        let matinal = dias.values.filter { $0.hrvMatinal }.count * 2 >= dias.values.filter { $0.hrv != nil }.count
        func siguientes(_ f: (Habitos) -> Bool) -> [ResumenDia] {
            reg.habitos.compactMap { d, h in f(h) ? dias[Cal.sumar(d, 1)] : nil }.filter { $0.recuperacion != nil }
        }
        func media(_ q: [ResumenDia], _ f: (ResumenDia) -> Double?) -> Double? {
            let v = q.compactMap(f)
            return v.count >= 3 ? Est.media(v) : nil
        }
        func resta(_ q: [ResumenDia], _ s: [ResumenDia], _ f: (ResumenDia) -> Double?) -> Double? {
            guard let a = media(q, f), let b = media(s, f) else { return nil }
            return a - b
        }
        let sin = dias.values.filter { reg.tomo(Cal.sumar($0.dia, -1)) == false && $0.recuperacion != nil }
        let grupos = gruposTragos.map { g -> GrupoTragos in
            let q = siguientes { $0.tragos.map { g.rango.contains($0) } ?? false }
            var x = GrupoTragos(nombre: g.nombre, noches: q.count)
            guard q.count >= minimo, sin.count >= minimo else { return x }
            x.diferencia = resta(q, sin) { $0.recuperacion }
            x.pulso = resta(q, sin) { $0.noche == nil ? nil : $0.reposo?.valor }
            x.hrv = resta(q, sin) { $0.hrvMatinal == matinal && (matinal || $0.hrvNoche == true) ? $0.hrv?.valor : nil }
            x.sueno = resta(q, sin) { $0.noche?.minutos }
            return x
        }
        return ImpactoTragos(sin: sin.count, grupos: grupos)
    }

    static func semana(_ r: Resultado, _ reg: Registro, _ hoy: Dia) -> [Avance] {
        let lunes = Cal.lunes(hoy)
        let dias = (0..<7).map { Cal.sumar(lunes, $0) }
        let res = r.dias.filter { dias.contains($0.dia) }
        let hab = dias.compactMap { reg.habitos[$0] }
        // En receso no se pide entrenar.
        let parado = dias.filter { $0 <= hoy }.contains { reg.receso($0) != nil }
        let q = [
            Avance(id: "dormir", nombre: "Dormir 7 h o más", hecho: res.filter { ($0.noche?.minutos ?? 0) >= 420 }.count, meta: reg.metas.dormir, unidad: "noches"),
            Avance(id: "pantalla", nombre: "Menos de 30 min de celular en la cama", hecho: hab.filter { $0.pantalla.map { $0 < 30 } ?? false }.count, meta: reg.metas.pantalla, unidad: "noches"),
            Avance(id: "entrenar", nombre: "Entrenar", hecho: res.filter { $0.actividades.contains { $0.b - $0.a >= 1200 } }.count, meta: reg.metas.entrenar, unidad: "días"),
            Avance(id: "creatina", nombre: "Tomar creatina", hecho: hab.filter { $0.creatina == true }.count, meta: reg.metas.creatina, unidad: "días")
        ]
        let sin = Set((reg.apagados ?? []).map(\.rawValue))
        return q.filter { !(parado && $0.id == "entrenar") && !sin.contains($0.id) }
    }
}
