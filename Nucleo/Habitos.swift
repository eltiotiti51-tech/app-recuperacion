import Foundation

struct Impacto: Identifiable {
    var id: String { nombre }
    var nombre: String
    var diferencia: Double
    var con: Int
    var claro: Bool
}

struct Pendiente: Identifiable {
    var id: String { nombre }
    var nombre: String
    var con: Int
    var sin: Int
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
        (.alcohol, "Alcohol", { $0.alcohol }),
        (.salida, "Salida de noche", { $0.salida }),
        (.cafeina, "Cafeína, 2 tazas o más", { h in h.cafeina.map { $0 >= 2 } }),
        (.pantalla, "Celular en la cama, más de 30 min", { h in h.pantalla.map { $0 > 30 } }),
        (.creatina, "Creatina", { $0.creatina }),
        (.suplementos, "Suplementos", { $0.suplementos })
    ]

    /// Compara la recuperación del día siguiente, con y sin cada hábito, en 90 días.
    static func impacto(_ r: Resultado, _ reg: Registro) -> (listos: [Impacto], faltan: [Pendiente]) {
        let dias = Dictionary(r.dias.suffix(90).map { ($0.dia, $0) }, uniquingKeysWith: { a, _ in a })
        var listos: [Impacto] = [], faltan: [Pendiente] = []
        func evaluar(_ nombre: String, _ pares: [(Bool, Double)]) {
            let c = pares.filter(\.0).map(\.1), s = pares.filter { !$0.0 }.map(\.1)
            guard c.count >= minimo, s.count >= minimo else {
                faltan.append(Pendiente(nombre: nombre, con: c.count, sin: s.count))
                return
            }
            let d = Est.media(c) - Est.media(s)
            let error = (pow(Est.desv(c), 2) / Double(c.count) + pow(Est.desv(s), 2) / Double(s.count)).squareRoot()
            listos.append(Impacto(nombre: nombre, diferencia: d, con: c.count, claro: abs(d) > 1.3 * error && abs(d) >= 1))
        }
        evaluar("Dormir 7 h o más", dias.values.compactMap { d in
            guard let n = d.noche, let x = d.recuperacion else { return nil }
            return (n.minutos >= 420, x)
        })
        for (h, nombre, f) in pruebas where reg.seguidos.contains(h) {
            evaluar(nombre, reg.habitos.compactMap { d, h in
                guard let v = f(h), let x = dias[Cal.sumar(d, 1)]?.recuperacion else { return nil }
                return (v, x)
            })
        }
        return (listos.sorted { $0.diferencia > $1.diferencia }, faltan)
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
