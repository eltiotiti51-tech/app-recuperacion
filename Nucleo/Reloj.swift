import Foundation

/// Lo que ya se sumó al diario desde el reloj, para no contarlo dos veces.
struct DelReloj: Codable, Equatable {
    var tragos = 0
    var tazas = 0
}

extension Registro {
    /// Cafeína de una taza de 250 ml, en mg.
    static let taza = 107.0

    /// Suma lo anotado en el reloj, que llega por Salud, sin pisar lo corregido a mano.
    /// Lo de antes de las 05:00 va en el día anterior.
    @discardableResult
    mutating func sumarReloj(tragos: [Muestra], cafeina: [Muestra], desde: Dia) -> Bool {
        // Sin nada que leer no se resta: puede faltar el permiso.
        if tragos.isEmpty && cafeina.isEmpty { return false }
        func dia(_ m: Muestra) -> Dia { Cal.dia(m.t - 5 * 3600) }
        let t = Dictionary(grouping: tragos, by: dia), c = Dictionary(grouping: cafeina, by: dia)
        let antes = habitos
        for d in Set(t.keys).union(c.keys).union(habitos.filter { $0.value.reloj != nil }.keys) where d >= desde {
            var h = habitos[d] ?? Habitos()
            let previo = h.reloj ?? DelReloj()
            let ahora = DelReloj(tragos: Int((t[d] ?? []).reduce(0) { $0 + $1.v }.rounded()),
                                 tazas: (c[d] ?? []).reduce(0) { $0 + Int(($1.v / Registro.taza).rounded()) })
            guard ahora != previo else { continue }
            if ahora.tragos != previo.tragos {
                let n = max(0, (h.tragos ?? 0) + ahora.tragos - previo.tragos)
                // Borrar lo anotado por error no es lo mismo que no haber tomado.
                if n == 0 { (h.tragos, h.alcohol) = (nil, nil) } else { h.anotar(tragos: n) }
            }
            if ahora.tazas != previo.tazas {
                let n = max(0, (h.cafeina ?? 0) + ahora.tazas - previo.tazas)
                let ultima = c[d]?.map(\.t).max().map { Int(($0 - Cal.inicio(d)) / 60) }
                h.cafeina = n == 0 ? nil : n
                h.ultimaTaza = n == 0 ? nil : ahora.tazas > previo.tazas ? [h.ultimaTaza, ultima].compactMap { $0 }.max() : ultima
            }
            h.reloj = ahora
            habitos[d] = h
        }
        return habitos != antes
    }
}
