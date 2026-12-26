import Foundation

/// Una parte del puntaje de recuperación, lista para mostrarla: cuente hoy o no.
struct ParteRecuperacion: Identifiable {
    var id: String { nombre }
    var nombre: String
    var corto: String
    var icono: String
    /// Lo que pesa cuando están las tres.
    var pesoNormal: Double
    /// Lo que pesó hoy. Nulo si no contó.
    var peso: Double?
    var nivel = 0.0
    var puntos = 0
    /// Para la tarjeta chica.
    var breve: String
    var frase: String
    var titulo: String
    var valor: Double?
    var unidad: String
    var rango: Rango?
    /// Qué es la franja de color del rango.
    var franja: String
    var explica: String
    var cuenta: Bool { peso != nil }

    static func lista(_ d: ResumenDia) -> [ParteRecuperacion] {
        guard let r = d.recuperacion, let q = d.aportes, !q.isEmpty else { return [] }
        let e = Aportes.enteros(q, recuperacion: r)
        func aporte(_ n: String) -> (Aporte, Int)? { q.firstIndex { $0.nombre == n }.map { (q[$0], e[$0]) } }
        func frase(_ n: String, _ p: Int) -> String { p == 0 ? "Tu \(n) no movió el puntaje hoy." : "Tu \(n) \(p > 0 ? "sumó" : "restó") \(abs(p)) \(abs(p) == 1 ? "punto" : "puntos") hoy." }
        /// Dónde cayó en el rango: −2 bajo, −1 parte baja, 0 al medio, 1 parte alta, 2 sobre el rango.
        func lugar(_ m: Metrica?) -> Int? {
            guard let m, let x = m.rango else { return nil }
            let f = (m.valor - x.bajo) / max(1e-6, x.alto - x.bajo)
            return f < 0 ? -2 : f > 1 ? 2 : f < 0.33 ? -1 : f > 0.67 ? 1 : 0
        }
        let grande = d.hrvMatinal || aporte("HRV") == nil
        var lista: [ParteRecuperacion] = []

        let h = aporte("HRV"), lh = lugar(d.hrv)
        lista.append(ParteRecuperacion(nombre: "HRV", corto: "HRV", icono: "waveform.path.ecg", pesoNormal: grande ? 0.5 : 0.4, peso: h?.0.peso, nivel: h?.0.nivel ?? 0, puntos: h?.1 ?? 0,
            breve: h == nil ? "Sin lectura hoy" : lh.map { ["Más baja que lo tuyo", "Algo baja", "En lo tuyo", "Algo alta", "Más alta que lo tuyo"][$0 + 2] } ?? "Calibrando",
            frase: h.map { frase("HRV", $0.1) } ?? "Hoy no hay HRV.", titulo: d.hrvMatinal ? "HRV al despertar" : "HRV de la noche", valor: h == nil ? nil : d.hrv?.valor, unidad: "ms", rango: d.hrv?.rango, franja: "lo tuyo",
            explica: h == nil ? "Haz Respirar 1 minuto apenas despiertes, o duerme con el reloj puesto."
                : lh.map { ["Está bajo tu rango. Puede ser cansancio, poco sueño, alcohol o que te estés enfermando.", "Está en la parte baja de tu rango.", "Está en lo habitual para ti.", "Está en la parte alta de tu rango. Suele pasar cuando el cuerpo descansó.", "Está sobre tu rango. Suele ser buena señal."][$0 + 2] }
                ?? "Todavía hay pocos días parecidos para saber cuál es tu rango. Mientras tanto se compara con tus otras lecturas."))

        let p = aporte("Pulso en reposo"), lp = lugar(d.reposo)
        let faltan = d.pulsoFaltan.map { "\($0) \($0 == 1 ? "noche" : "noches")" }
        lista.append(ParteRecuperacion(nombre: "Pulso en reposo", corto: "Pulso", icono: "heart.fill", pesoNormal: grande ? 0.25 : 0.3, peso: p?.0.peso, nivel: p?.0.nivel ?? 0, puntos: p?.1 ?? 0,
            breve: p == nil ? (faltan.map { "Faltan \($0)".replacingOccurrences(of: "Faltan 1 ", with: "Falta 1 ") } ?? "Sin lectura hoy") : lp.map { ["Más bajo que lo tuyo", "Algo bajo", "En lo tuyo", "Algo alto", "Más alto que lo tuyo"][$0 + 2] } ?? "",
            frase: p.map { frase("pulso en reposo", $0.1) } ?? "Tu pulso todavía no cuenta.", titulo: "Pulso en reposo", valor: d.reposo?.valor, unidad: "lpm", rango: d.reposo?.rango, franja: "lo tuyo",
            explica: p == nil ? (faltan == nil ? "El reloj no alcanzó a medirlo hoy. Duerme con él puesto." : "Zenit necesita \(Motor.diasMinimos) noches con el reloj para saber cuál es el tuyo. Mientras tanto, lo demás pesa más.")
                : lp.map { ["Está bajo tu rango. Suele ser buena señal.", "Está en la parte baja de tu rango. Suele pasar cuando el cuerpo descansó.", "Está en lo habitual para ti.", "Está en la parte alta de tu rango.", "Está sobre tu rango. Puede ser cansancio, poco sueño, alcohol o que te estés enfermando."][$0 + 2] } ?? ""))

        let s = aporte("Sueño")
        lista.append(ParteRecuperacion(nombre: "Sueño", corto: "Sueño", icono: "moon.fill", pesoNormal: grande ? 0.25 : 0.3, peso: s?.0.peso, nivel: s?.0.nivel ?? 0, puntos: s?.1 ?? 0,
            breve: s == nil ? "Sin noche hoy" : s!.1 > 1 ? "Buena noche" : s!.1 < -1 ? "Mala noche" : "Noche normal",
            frase: s.map { frase("sueño", $0.1) } ?? "Hoy no hay sueño registrado.", titulo: "Puntaje de sueño", valor: s == nil ? nil : d.noche?.puntaje, unidad: "de 100", rango: s == nil ? nil : Rango(bajo: 59, alto: 91), franja: "normal",
            explica: d.noche.map { "Dormiste \(F.duracion($0.minutos)). Un puntaje de 75 no suma ni resta." } ?? "Duerme con el reloj puesto o anota la noche a mano en Sueño."))
        return lista
    }

    /// "Amaneciste 17 puntos sobre un día normal tuyo."
    static func titular(_ r: Double) -> (antes: String, clave: String, despues: String) {
        let k = Int(r.rounded()) - Int(Aportes.normal.rounded())
        return k == 0 ? ("Amaneciste como en ", "un día normal", " tuyo.") : ("Amaneciste ", "\(abs(k)) \(abs(k) == 1 ? "punto" : "puntos") \(k > 0 ? "sobre" : "bajo")", " un día normal tuyo.")
    }
}

/// Un tramo de la barra de "Paso a paso", en la escala de 0 a 100.
struct TramoBarra: Equatable {
    var nombre: String
    var icono: String
    var a: Double
    var b: Double
    var puntos: Int

    /// Primero lo que sumó y después lo que restó, para que la barra crezca y luego retroceda hasta el puntaje.
    static func lista(_ q: [ParteRecuperacion]) -> [TramoBarra] {
        var v = Aportes.normal.rounded()
        var r = [TramoBarra(nombre: "", icono: "calendar", a: 0, b: v, puntos: Int(v))]
        for x in q.filter({ $0.puntos > 0 }) + q.filter({ $0.puntos < 0 }) {
            let n = v + Double(x.puntos)
            r.append(TramoBarra(nombre: x.nombre, icono: x.icono, a: min(v, n), b: max(v, n), puntos: x.puntos))
            v = n
        }
        return r
    }
}
