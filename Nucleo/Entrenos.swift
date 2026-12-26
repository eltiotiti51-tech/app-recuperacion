import Foundation

/// Arregla lo que pasa al grabar: entrenamientos que nadie detuvo y los que quedaron en dos aplicaciones.
enum Entrenos {
    static let tope = 8.0 * 3600
    private static let ventana = 600.0

    /// Si terminó en pausa y nadie la retomó, el final es cuando empezó esa pausa.
    static func fin(_ b: Double, eventos: [(t: Double, pausa: Bool)]) -> Double {
        var desde: Double?
        for e in eventos.sorted(by: { $0.t < $1.t }) where e.t <= b { desde = e.pausa ? desde ?? e.t : nil }
        return desde.map { b - $0 >= 600 ? $0 : b } ?? b
    }

    /// Hora en que el pulso volvió a la calma, cuando el entrenamiento siguió abierto. Nulo si no hay que corregir.
    static func cierre(_ a: Double, _ b: Double, _ pulso: [Muestra], reposo: Double) -> Double? {
        guard b - a >= 75 * 60 else { return nil }
        let q = Array(pulso.corte(a, min(b, a + 24 * 3600)) { $0.t })
        let n = Int(((min(b, a + 24 * 3600) - a) / ventana).rounded(.up))
        let medias = (0..<n).map { i -> Double? in
            let v = q.corte(a + Double(i) * ventana, a + Double(i + 1) * ventana - 0.001) { $0.t }.map(\.v)
            return v.isEmpty ? nil : Est.media(v)
        }
        let inicio = medias.prefix(6).compactMap { $0 }
        guard inicio.count >= 2 else { return nil }
        let ref = Est.percentil(inicio, 0.75)
        guard ref - reposo >= 25 else { return nil }
        let corte = reposo + 0.6 * (ref - reposo)
        let activo = medias.map { ($0 ?? 0) >= corte }
        let limite: Double
        if b - a > tope {
            // Horas o días abierto: vale hasta la primera calma de 40 minutos.
            guard let i = (1..<max(2, n)).first(where: { i in i < n && !activo[i..<min(n, i + 4)].contains(true) }) else { return nil }
            limite = a + Double(i) * ventana
        } else {
            guard let j = activo.lastIndex(of: true) else { return nil }
            limite = a + Double(j + 1) * ventana
            // Un tramo suave al final sigue siendo ejercicio: solo se corta si el pulso volvió de verdad a la calma.
            let cola = medias[(j + 1)...].compactMap { $0 }
            guard b - limite >= 1200, cola.count >= 2, Est.media(cola) < reposo + 0.45 * (ref - reposo) else { return nil }
        }
        return q.last { $0.t <= limite && $0.v >= corte }?.t
    }

    /// Una misma actividad grabada en dos partes queda una sola vez, con el tramo más largo.
    static func unir(_ q: [Entreno]) -> [Entreno] {
        var r: [Entreno] = []
        for e in q.sorted(by: { $0.a < $1.a }) {
            guard let i = r.firstIndex(where: { $0.fuerza == e.fuerza && min($0.b, e.b) - max($0.a, e.a) > 0.5 * min($0.b - $0.a, e.b - e.a) }) else { r.append(e); continue }
            let largo = e.b - e.a > r[i].b - r[i].a ? e : r[i], corto = e.b - e.a > r[i].b - r[i].a ? r[i] : e
            var u = largo
            u.km = [largo.km, corto.km].compactMap { $0 }.max()
            u.origen = sumar(largo.origen, corto.origen)
            r[i] = u
        }
        return r
    }

    static func sumar(_ a: String?, _ b: String?) -> String? {
        guard let a else { return b }
        guard let b, !a.contains(b) else { return a }
        return a + " y " + b
    }
}
