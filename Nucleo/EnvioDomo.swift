import Foundation

/// Lo único que Zenit le manda a Domo, la pantalla de la pared: cuánto dormiste, si entrenaste y tu diario.
/// Pulso, HRV, recuperación, estrés, esfuerzo, horas exactas y notas no tienen dónde ir.
struct EnvioDomo: Encodable, Equatable {
    struct Jornada: Encodable, Equatable {
        var fecha: String
        /// Minutos dormidos.
        var sueno: Int?
        var entreno: Bool
        var receso: Bool
        var creatina: Bool?
        var suplementos: Bool?
        var alcohol: Bool?
        var salida: Bool?
        var cafeina: Int?
        var pantalla: Int?
    }

    static let ventana = 14

    /// Minutos de sueño que necesitas esta noche.
    var necesidad: Int
    /// Hora habitual de despertar, en minutos desde la medianoche; nil hasta tener noches suficientes.
    var despierta: Int?
    var seguidos: [String]
    var metaEntrenar: Int
    var dias: [Jornada]

    init(_ r: Resultado, _ reg: Registro, hoy: Dia) {
        func entre(_ v: Double, _ a: Int, _ b: Int) -> Int { v.isFinite ? min(b, max(a, Int(v.rounded()))) : a }
        necesidad = entre(r.necesidadHoy, 240, 900)
        // El motor cuenta desde las 18:00 del día anterior.
        despierta = r.habitualDespertar.map { (entre($0, 0, 2880) + 1080) % 1440 }
        seguidos = reg.seguidos.map(\.rawValue)
        metaEntrenar = min(7, max(0, reg.metas.entrenar))
        let resumen = Dictionary(r.dias.suffix(EnvioDomo.ventana + 2).map { ($0.dia, $0) }, uniquingKeysWith: { _, b in b })
        dias = (0..<EnvioDomo.ventana).reversed().compactMap { atras -> Jornada? in
            let d = Cal.sumar(hoy, -atras), x = resumen[d], h = reg.habitos[d]
            // Un día del que no se sabe nada no se manda, salvo hoy.
            guard d == hoy || h != nil || x?.noche != nil || !(x?.actividades ?? []).isEmpty else { return nil }
            return Jornada(fecha: String(format: "%04d-%02d-%02d", d / 10000, d / 100 % 100, d % 100),
                           sueno: x?.noche.map { entre($0.minutos, 0, 1440) },
                           entreno: (x?.actividades ?? []).contains { $0.b - $0.a >= 1200 },
                           receso: reg.receso(d) != nil,
                           creatina: h?.creatina, suplementos: h?.suplementos, alcohol: h?.alcohol, salida: h?.salida,
                           cafeina: h?.cafeina.map { min(50, max(0, $0)) }, pantalla: h?.pantalla.map { min(1440, max(0, $0)) })
        }
    }
}
