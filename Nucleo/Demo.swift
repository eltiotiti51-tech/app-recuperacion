import Foundation

/// Datos inventados para probar las pantallas. No son de nadie.
enum Demo {
    struct Azar {
        var s: UInt64 = 20261224
        mutating func u() -> Double {
            s = s &* 6364136223846793005 &+ 1442695040888963407
            return Double(s >> 33) / Double(1 << 31)
        }
        mutating func n(_ m: Double, _ d: Double) -> Double { m + d * ((0..<12).reduce(0.0) { x, _ in x + u() } - 6) }
    }

    static func crear(_ ahora: Double) -> (Datos, Registro, [Sesion]) {
        var az = Azar(), d = Datos(), r = Registro(), ses: [Sesion] = []
        let hoy = Cal.dia(ahora)
        r.nacimiento = ahora - 24 * 365.2425 * 86400
        d.altura = 1.76
        for k in (0..<150).reversed() {
            let dia = Cal.sumar(hoy, -k), t0 = Cal.inicio(dia)
            let fin = t0 + 86400
            let salida = az.u() < 0.18 && k > 0, alcohol = salida && az.u() < 0.7
            let forma = (k == 0 ? 0.7 : az.n(0, 0.8)) - (alcohol ? 1.3 : 0) - (salida ? 0.6 : 0)
            let a = t0 + (salida ? 4.3 : 1.9) * 3600 + az.n(0, 1500), b = t0 + (salida ? 11.6 : 9.6) * 3600 + az.n(0, 1500)
            let reposo = 55 - 2 * forma + az.n(0, 0.8)
            let entrena = k % 7 != 1 && k % 7 != 4 && az.u() < 0.8
            // Salida en bicicleta que quedó sin detener.
            let bici = k == 1 || k == 8
            let ge = t0 + 17.5 * 3600 + az.n(0, 600), gf = ge + 68 * 60
            var t = t0
            while t < fin && t < ahora {
                let durmiendo = t > a && t < b
                let gym = (entrena || bici) && t > ge && t < gf
                let camina = t > t0 + 19.3 * 3600 && t < t0 + 19.7 * 3600
                let sin = !durmiendo && t > t0 + 12.6 * 3600 && t < t0 + 17.1 * 3600
                if !sin {
                    let h = (t - t0) / 3600
                    let pico = h > 10.6 && h < 11.7 ? 14.0 * sin2((h - 10.6) / 1.1) : 0
                    let v = durmiendo ? reposo + 1 + 5 * abs((t - a) / (b - a) - 0.6) : gym ? 122 + 20 * sin2((t - ge) / 400) : camina ? 104 : reposo + 21 + pico
                    d.pulso.append(Muestra(t: t, v: v + az.n(0, durmiendo ? 1.2 : 3)))
                }
                t += gym ? 20 : 240 + az.u() * 60
                if camina { d.pasos.append(Tramo(a: t, b: t + 240, v: 420)) }
            }
            for h in [11, 13, 15, 20, 22] where t0 + Double(h) * 3600 < ahora { d.pasos.append(Tramo(a: t0 + Double(h) * 3600, b: t0 + Double(h) * 3600 + 500, v: 900 + az.u() * 700)) }
            d.energia.append(Tramo(a: t0 + 36000, b: t0 + 36060, v: 420 + (entrena ? 200 : 0) + az.n(0, 30)))
            let hrv = 57 * exp(0.13 * forma)
            for q in [a + 7200, b - 5400, b + 300] where q < ahora { let v = hrv * exp(az.n(0, 0.05)); d.hrv.append(LecturaHRV(t: q, sdnn: v, rmssd: v)) }
            d.reposo.append(Muestra(t: b, v: reposo + 1))
            d.respiracion += (0..<6).map { Muestra(t: a + Double($0 + 1) * 3000, v: 14.2 - 0.2 * forma + az.n(0, 0.3)) }
            if k % 9 == 0 { d.vo2.append(Muestra(t: t0 + 70000, v: 47 - Double(k) / 110)) }
            if k % 20 == 0 { d.masaMagra.append(Muestra(t: t0 + 50000, v: 60)) }
            if bici, !entrena { d.entrenos.append(Entreno(a: ge, b: gf + 1560, nombre: "Bicicleta", fuerza: false, km: 24.6, origen: "Strava")) }
            if entrena, ge < ahora {
                let titulo = ["Pecho y tríceps", "Espalda y bíceps", "Hombros"][k % 3]
                d.entrenos.append(Entreno(a: ge, b: gf, nombre: "Fuerza", fuerza: true, origen: "Apple Watch"))
                let base = 62 + Double(150 - k) / 12
                ses.append(Sesion(a: ge, b: gf, titulo: titulo, series: (0..<18).map { i in
                    Serie(ejercicio: "\(titulo), ejercicio \(i / 3 + 1)", nota: "", tipo: "normal", peso: (base + Double(i)).rounded(), reps: 7)
                }))
            }
            // La salida de anoche se anota en el día anterior.
            r.habitos[Cal.sumar(dia, -1)] = Habitos(alcohol: alcohol, salida: salida, cafeina: az.u() < 0.4 ? 2 : 1, pantalla: az.u() < 0.35 ? 45 : 15, creatina: az.u() < 0.8, suplementos: az.u() < 0.5)
            let y = Cal.sumar(dia, -1)
            let tarde = r.habitos[y]?.cafeina == 2
            r.habitos[y]?.ultimaTaza = tarde ? 17 * 60 + 30 : 10 * 60 + 30
            if k == 0 { r.habitos[dia] = Habitos(alcohol: false, salida: false, creatina: true, suplementos: false) }
        }
        d.ordenar()
        return (d, r, ses)
    }

    private static func sin2(_ x: Double) -> Double { let s = sin(.pi * x); return s * s }
}
