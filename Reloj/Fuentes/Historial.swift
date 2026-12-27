import Foundation

/// Resultados guardados en el reloj, para comparar cada prueba con las propias.
struct Historial {
    struct Dato: Codable { var t: Date; var v: Double }

    static func todos(_ id: String) -> [Dato] {
        UserDefaults.standard.data(forKey: "hist-" + id).flatMap { try? JSONDecoder().decode([Dato].self, from: $0) } ?? []
    }

    static func guardar(_ id: String, _ v: Double) {
        let q = Array((todos(id) + [Dato(t: Date(), v: v)]).suffix(120))
        UserDefaults.standard.set(try? JSONEncoder().encode(q), forKey: "hist-" + id)
    }

    static func deHoy(_ id: String) -> Double? { todos(id).last { $0.t >= Salud.inicioDelDia }?.v }

    /// Lo propio: la mediana de los días anteriores, desde 5 mediciones.
    static func habitual(_ id: String) -> Double? {
        let q = todos(id).filter { $0.t < Salud.inicioDelDia }.suffix(28).map(\.v)
        return q.count >= 5 ? mediana(Array(q)) : nil
    }

    /// Cuántas faltan para poder comparar.
    static func faltan(_ id: String) -> Int { max(0, 5 - todos(id).filter { $0.t < Salud.inicioDelDia }.count) }

    static func mediana(_ x: [Double]) -> Double {
        guard !x.isEmpty else { return 0 }
        let v = x.sorted()
        return v.count % 2 == 1 ? v[v.count / 2] : (v[v.count / 2 - 1] + v[v.count / 2]) / 2
    }
}
