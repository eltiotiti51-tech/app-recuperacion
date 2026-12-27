import Foundation

// motor pruebas            comprobaciones rápidas
// motor <carpeta> <fecha>  calcula con archivos locales; la carpeta nunca va en el repositorio

let args = CommandLine.arguments

func leer(_ carpeta: String, _ f: String) -> [[Double]] {
    guard let s = try? String(contentsOfFile: carpeta + "/" + f, encoding: .utf8) else { return [] }
    return s.split(separator: "\n").map { $0.split(separator: ",", omittingEmptySubsequences: false).map { Double($0) ?? .nan } }
}

var fallas = 0
func ver(_ nombre: String, _ ok: Bool, _ extra: String = "") {
    print((ok ? "ok    " : "FALLA ") + nombre + (extra.isEmpty ? "" : "  " + extra))
    if !ok { fallas += 1 }
}

func mostrar(_ r: Resultado, _ n: Int) {
    for d in r.dias.suffix(n) {
        let s = d.noche
        var t = "\(d.dia) rec \(d.recuperacion.map { F.n($0) } ?? "--")\(d.calibrando ? "*" : " ") "
        t += "hrv \(d.hrv.map { F.n($0.valor) + "/" + ($0.z.map { F.n($0, 1) } ?? "?") } ?? "--") rep \(d.reposo.map { F.n($0.valor) + "/" + ($0.z.map { F.n($0, 1) } ?? "?") } ?? "--") "
        t += s.map { "sueño \(F.hora($0.a))-\(F.hora($0.b)) \(F.duracion($0.minutos)) p\(F.n($0.puntaje)) ef\(F.n($0.eficiencia * 100)) \($0.origen.rawValue)" } ?? "sin noche"
        if let q = s?.inquietos { t += " inq \(q.count)/\(q.filter(\.posibleDespertar).count)" }
        if let q = d.signos { t += " sig " + q.map { "\($0.tipo.rawValue.prefix(1))\($0.z.map { F.n($0, 1) } ?? "?")" }.joined(separator: ",") + (d.signosAlerta ? " ALERTA" : "") }
        let e = d.estres.compactMap(\.valor)
        t += " | esf \(d.esfuerzo.map { F.n($0, 1) } ?? "--") z \(d.zonas.map { F.n($0) }.joined(separator: "/")) pasos \(F.miles(d.pasos)) deuda \(d.deuda.map { F.duracion($0) } ?? "--")"
        if !e.isEmpty { t += " estres \(F.n(Est.media(e), 1)) max \(F.n(e.max()!, 1))" }
        for a in d.actividades { t += "\n      \(a.nombre) \(F.duracion((a.b - a.a) / 60)) esf \(F.n(a.esfuerzo, 1))\(a.estimado ? "~" : "") pulso \(a.pulso.map { F.n($0) } ?? "--") \(a.tonelaje.map { F.miles($0) + " kg" } ?? "")\(a.abierto == true ? " CORREGIDO" : "") \(Textos.zonas(a.zonas ?? []))" }
        print(t)
    }
    print("máximo", F.n(r.pulsoMaximo), "rango", r.rangoRecuperacion.map { "\(F.n($0.bajo))-\(F.n($0.alto))" } ?? "--", "necesidad", F.duracion(r.necesidadHoy), "dormir", r.dormirCerca.map(F.horaNoche) ?? "--")
    if let e = r.edad {
        print("edad", F.n(e.real, 1), "estimada", F.n(e.estimada, 1), "ritmo", e.ritmo.map { F.n($0, 2) } ?? "--", "rango", e.rango, "faltan", e.faltan)
        for f in e.factores { print("   ", f.nombre, F.signo(f.anos, 1), f.detalle) }
    }
}

if args.count < 2 || args[1] == "pruebas" {
    ver("semana parte el lunes", Cal.lunes(20261224) == 20261221)
    ver("sumar cruza el año", Cal.sumar(20261231, 1) == 20270101)
    ver("miles", F.miles(451000) == "451.000" && F.miles(8460) == "8.460" && F.miles(12) == "12")
    ver("signos", F.n(-0.04, 1) == "0,0" && F.n(-1.25, 1).hasPrefix("−1,") && F.signo(3.2) == "+3")
    ver("hora de noche", F.horaNoche(480) == "02:00" && F.horaNoche(-30) == "17:30")
    ver("fechas de Hevy", Hevy.fecha("28 nov 2026, 12:53") == Hevy.fecha("2026-11-28 12:53:00") && Hevy.fecha("28 nov 2026, 12:53") != nil)
    let csv = "\"title\",\"start_time\",\"end_time\",\"description\",\"exercise_title\",\"superset_id\",\"exercise_notes\",\"set_index\",\"set_type\",\"weight_kg\",\"reps\"\r\n"
        + "\"A, \"\"b\"\"\",\"1 dic 2026, 10:00\",\"1 dic 2026, 11:00\",\"linea\nnueva\",\"Remo\",,\"\",0,\"warmup\",40,10\r\n"
        + "\"A, \"\"b\"\"\",\"1 dic 2026, 10:00\",\"1 dic 2026, 11:00\",\"\",\"Remo\",,\"\",1,\"normal\",60,10\r\n"
        + "\"A, \"\"b\"\"\",\"1 dic 2026, 10:00\",\"1 dic 2026, 11:00\",\"\",\"Jalón (Cable)\",,\"POLEA  DOBLE\",0,\"normal\",30,10\r\n"
        + "\"A, \"\"b\"\"\",\"1 dic 2026, 10:00\",\"1 dic 2026, 11:00\",\"\",\"Press (Mancuerna)\",,\"\",0,\"normal\",20,10\r\n"
    do {
        let s = try Hevy.leer(Data(csv.utf8))
        ver("CSV con comillas y saltos", s.count == 1 && s[0].titulo == "A, \"b\"" && s[0].series.count == 4)
        var r = Registro()
        ver("tonelaje sin calentamiento y polea a la mitad", s[0].tonelaje(r) == 600 + 150 + 200, F.n(s[0].tonelaje(r)))
        r.mancuernas[s[0].clave("Press (Mancuerna)")] = true
        ver("una sola mancuerna cuenta doble", s[0].tonelaje(r) == 600 + 150 + 400)
    } catch { ver("CSV", false, "\(error)") }
    do {
        // Entrenamientos sin detener y repetidos.
        let a = 1_800_000_000.0
        func serie(_ min: Int, _ f: (Int) -> Double) -> [Muestra] { (0..<min).map { Muestra(t: a + Double($0) * 60, v: f($0)) } }
        let olvidado = serie(180) { $0 < 80 ? 135 : 72 }
        let c = Entrenos.cierre(a, a + 180 * 60, olvidado, reposo: 55)
        ver("sin detener: cierra al bajar el pulso", c.map { abs($0 - a - 80 * 60) <= 600 } ?? false, c.map { F.n(($0 - a) / 60) } ?? "nulo")
        ver("detenido a tiempo no se toca", Entrenos.cierre(a, a + 90 * 60, serie(90) { _ in 135 }, reposo: 55) == nil)
        ver("una pausa larga en medio no lo corta", Entrenos.cierre(a, a + 200 * 60, serie(200) { (90..<130).contains($0) ? 75 : 135 }, reposo: 55) == nil)
        ver("vuelta a la calma corta no se corta", Entrenos.cierre(a, a + 95 * 60, serie(95) { $0 < 80 ? 135 : 85 }, reposo: 55) == nil)
        ver("terminar pedaleando suave no se corta", Entrenos.cierre(a, a + 124 * 60, serie(124) { $0 < 57 ? 142 : 106 }, reposo: 52) == nil)
        let dia = Entrenos.cierre(a, a + 29 * 3600, serie(300) { $0 < 80 ? 118 : 70 }, reposo: 55)
        ver("abierto más de un día", dia.map { abs($0 - a - 80 * 60) <= 600 } ?? false)
        ver("pausa que nadie retomó", Entrenos.fin(a + 9000, eventos: [(a + 100, true), (a + 160, false), (a + 5000, true), (a + 5600, true)]) == a + 5000)
        ver("pausa retomada", Entrenos.fin(a + 9000, eventos: [(a + 100, true), (a + 160, false)]) == a + 9000)
        let u = Entrenos.unir([Entreno(a: a, b: a + 3600, nombre: "Bicicleta", fuerza: false, km: 20, origen: "Strava"), Entreno(a: a + 60, b: a + 3900, nombre: "Bicicleta", fuerza: false, origen: "Apple Watch"),
                               Entreno(a: a + 9000, b: a + 12000, nombre: "Bicicleta", fuerza: false, origen: "Strava")])
        ver("misma salida en dos aplicaciones cuenta una vez", u.count == 2 && u[0].km == 20 && u[0].origen == "Apple Watch y Strava")
        let vieja = try JSONDecoder().decode(Actividad.self, from: Data(#"{"a":1,"b":2,"nombre":"x","esfuerzo":3,"estimado":false,"fuerza":false}"#.utf8))
        ver("lee actividades guardadas por la 1.5", vieja.zonas == nil && vieja.origen == nil)
        let ahora = Cal.inicio(20261224) + 21.5 * 3600, m = Demo.crear(ahora)
        let r = Motor(datos: m.0, registro: m.1, sesiones: m.2, ahora: ahora).calcular()
        let b = r.dias.suffix(2).first?.actividades.first
        ver("salida de demostración corregida", b?.abierto == true && b?.km == 24.6 && (b.map { ($0.b - $0.a) / 60 } ?? 0) < 80, b.map { "\(F.hora($0.a)) a \(F.hora($0.b)), \(Textos.zonas($0.zonas ?? []))" } ?? "")
        if let n = r.dias.last?.noche { ver("resumen del sueño", !Textos.resumenSueno(n).isEmpty, Textos.titularSueno(n) + ". " + Textos.resumenSueno(n)) }
    } catch { ver("entrenamientos", false, "\(error)") }
    do {
        // Esfuerzo por período.
        let h = 20261225
        ver("semana de lunes a domingo", Periodo.semana.tramo(0, hoy: h) == (20261221, 20261227) && Periodo.semana.tramo(1, hoy: h) == (20261214, 20261220))
        ver("mes completo", Periodo.mes.tramo(0, hoy: h) == (20261201, 20261231) && Periodo.mes.tramo(10, hoy: h) == (20260201, 20260228))
        ver("seis meses y año", Periodo.semestre.tramo(0, hoy: h) == (20260701, 20261231) && Periodo.ano.tramo(1, hoy: h) == (20250101, 20251231) && Periodo.ano.tramo(0, hoy: 20260315) == (20250401, 20260331))
        ver("rangos en palabras", F.rango(20261221, 20261227) == "21 a 27 dic 2026" && F.rango(20261130, 20261206) == "30 nov a 6 dic 2026" && F.rango(20261101, 20261130) == "Noviembre de 2026"
            && F.rango(20260701, 20261231) == "jul a dic 2026" && F.rango(20250401, 20260331) == "abr 2025 a mar 2026" && F.rango(20251229, 20260104) == "29 dic 2025 a 4 ene 2026")
        ver("reloj", F.reloj(5000) == "1:23:20" && F.reloj(65) == "1:05" && F.breve(72) == "1 h 12" && F.breve(8) == "8 min")
        let l = (1...5).map { Motor.limites($0, 192) }
        ver("límites de zona", l.map(\.bajo) == [96, 116, 135, 154, 173] && l[0].alto == 115 && l[4].alto == nil && (1...5).allSatisfy { Motor.zona(Double(l[$0 - 1].bajo), 192) == $0 } && (1...4).allSatisfy { Motor.zona(Double(l[$0 - 1].alto!), 192) == $0 }, "\(l.map(\.bajo))")
        func act(_ d: Dia, _ min: Double, _ z: [Double], km: Double? = nil, kg: Double? = nil) -> Actividad {
            Actividad(a: Cal.inicio(d) + 36000, b: Cal.inicio(d) + 36000 + min * 60, nombre: "x", esfuerzo: 8, pulso: nil, estimado: false, fuerza: kg != nil, tonelaje: kg, zonas: z, km: km)
        }
        let q = [DiaCarga(dia: 20261214, esfuerzo: 6, actividades: [act(20261214, 40, [10, 20, 0, 0, 0])]), DiaCarga(dia: 20261216, esfuerzo: 4, actividades: [act(20261216, 30, [10, 10, 0, 0, 0])]),
                 DiaCarga(dia: 20261220, esfuerzo: 9, actividades: [act(20261220, 300, [0, 0, 0, 0, 0])]),
                 DiaCarga(dia: 20261221, esfuerzo: 8, actividades: [act(20261221, 90, [10, 60, 5, 0, 0], km: 20.5)]), DiaCarga(dia: 20261222, esfuerzo: nil, actividades: []), DiaCarga(dia: 20261224, esfuerzo: 10, actividades: [act(20261224, 60, [20, 30, 5, 0, 0], kg: 5000)])]
        let b = Balance(.semana, 0, hoy: h, q)
        ver("balance de la semana", b.casillas.count == 7 && b.promedio == 9 && b.entrenamientos.first?.tonelaje == 5000 && b.minutos == 150 && b.km == 20.5 && b.tonelaje == 5000 && b.zonas == [30, 90, 10, 0, 0] && b.casillas[1].valor == nil && b.casillas[3].valor == 10)
        let m = Balance(.mes, 0, hoy: h, q), s6 = Balance(.semestre, 0, hoy: h, q), an = Balance(.ano, 0, hoy: h, q)
        ver("barras de mes, seis meses y año", m.casillas.count == 31 && m.casillas.filter { !$0.etiqueta.isEmpty }.map(\.etiqueta) == ["1", "8", "15", "22", "29"] && (26...28).contains(s6.casillas.count) && s6.casillas.filter { !$0.etiqueta.isEmpty }.count == 6
            && s6.casillas.last!.b == 20261231 && an.casillas.count == 12 && an.casillas.last?.etiqueta == "dic", "\(s6.casillas.count)")
        let te = Balance.tendencia(.semana, 0, hoy: h, q, Registro())
        ver("tendencia a la misma altura de la semana", te?.sube == true && te?.texto == "Entrenaste 1 h 20 min más que la semana anterior a esta altura, sobre todo en zona 2.", te?.texto ?? "nulo")
        var enReceso = Registro(); enReceso.recesos = [Receso(desde: 20261215, hasta: nil, motivo: "")]
        ver("sin tendencia en receso", Balance.tendencia(.semana, 0, hoy: h, q, enReceso) == nil)
        let ahora = Cal.inicio(20261224) + 21.5 * 3600, x = Demo.crear(ahora), mo = Motor(datos: x.0, registro: x.1, sesiones: x.2, ahora: ahora), r = mo.calcular()
        let viejo = mo.cargas(20261101, 20261130, maximo: r.pulsoMaximo), mismo = r.dias.filter { $0.dia >= 20261101 && $0.dia <= 20261130 && $0.esfuerzo != nil }
        ver("el historial largo da lo mismo que el reciente", viejo.map(\.dia) == mismo.map(\.dia) && zip(viejo, mismo).allSatisfy { abs($0.esfuerzo! - $1.esfuerzo!) < 1e-9 && $0.actividades == $1.actividades }, "\(viejo.count) días")
        // Sueño, recuperación y estrés por período.
        func noche(_ d: Dia, _ a: Double, _ horas: Double) -> ResumenDia {
            var x = ResumenDia(dia: d), n = Noche(a: Cal.inicio(d) + a * 3600, b: Cal.inicio(d) + (a + horas) * 3600, despierto: [], origen: .salud, minutos: horas * 60, eficiencia: 1)
            n.puntaje = 80; n.necesidad = 480; x.noche = n
            return x
        }
        let z = (14...18).map { noche(20261200 + $0, 1, 6.5) } + [noche(20261221, -1, 7.5), noche(20261222, 1, 7.5), noche(20261223, 0, 8), noche(20261224, 0, 7)]
        let bs = BalanceSueno(20261221, 20261227, z)
        ver("promedios del sueño", bs.noches.map(\.dia) == [20261224, 20261223, 20261222, 20261221] && bs.minutos == 450 && bs.saldo == -30 && F.horaExacta(bs.dormir) == "00:00" && F.horaExacta(bs.despertar) == "07:30", "\(F.horaExacta(bs.dormir)) a \(F.horaExacta(bs.despertar))")
        ver("tendencia del sueño", BalanceSueno.tendencia(.semana, 0, hoy: h, z)?.texto == "Dormiste 1 h más por noche que la semana anterior." && BalanceSueno.tendencia(.semana, 0, hoy: h, Array(z.dropLast())) == nil, BalanceSueno.tendencia(.semana, 0, hoy: h, z)?.texto ?? "nulo")
        ver("sin noches", BalanceSueno(20250101, 20250131, z).minutos == nil)
        let br = BalanceRecuperacion(20261201, 20261231, r.dias), rec = r.dias.filter { $0.dia >= 20261201 }.compactMap(\.recuperacion)
        ver("balance de recuperación", br.niveles.reduce(0, +) == rec.count && abs((br.promedio ?? 0) - Est.media(rec)) < 1e-9 && br.mejor?.v == rec.max() && br.hrv != nil && br.reposo != nil, "\(br.niveles)")
        let be = BalanceEstres(20261201, 20261231, r.dias)
        ver("balance de estrés", be.dias >= 20 && be.horas.compactMap { $0 }.count >= 10 && be.minutos.reduce(0, +) > 60 && be.minutos.reduce(0, +) < 1200 && be.horas[3] == nil, "\(be.dias) días, \(be.minutos.map { F.n($0) }), punta \(be.punta ?? -1)")
        ver("estrés de meses anteriores", r.dias.filter { $0.dia >= 20261101 && $0.dia < 20261201 && $0.estresMedio != nil }.count >= 25)
        for p in [Periodo.semana, .mes] { print("    ", p.rawValue, BalanceSueno.tendencia(p, 0, hoy: 20261224, r.dias)?.texto ?? "-", BalanceRecuperacion.tendencia(p, 0, hoy: 20261224, r.dias)?.texto ?? "-", BalanceEstres.tendencia(p, 0, hoy: 20261224, r.dias)?.texto ?? "-") }
        let pas = Motor.pasados(x.0, x.1, x.2, antesDe: 20261201, pasadas: 1).filter { $0.dia >= 20261101 }, igual = r.dias.filter { $0.dia >= 20261101 && $0.dia < 20261201 }
        ver("los meses antiguos dan lo mismo", pas.map(\.dia) == igual.map(\.dia) && zip(pas, igual).allSatisfy { $0.noche?.minutos == $1.noche?.minutos && abs(($0.recuperacion ?? 0) - ($1.recuperacion ?? 0)) < 3 }, "\(pas.count) días")
        // La deuda parte bajo las 7 horas y se paga sobre las 8.
        func deuda(_ horas: [Double]) -> (Double?, Double?) {
            var g = Registro()
            for (i, v) in horas.enumerated() { let t = Cal.inicio(Cal.sumar(20261224, i + 1 - horas.count)); g.horarios[Cal.dia(t)] = Horario(a: t, b: t + v * 3600) }
            let y = Motor(datos: Datos(), registro: g, sesiones: [], ahora: ahora).calcular().hoy
            return (y?.deuda, y?.noche?.minutos)
        }
        let d1 = deuda([7.25, 7.5, 7, 7.9]), d2 = deuda([6, 6.5]), d3 = deuda([9, 6]), d4 = deuda([6, 8.5])
        ver("entre 7 y 8 horas no hay deuda", d1.0 == 0, "\(d1)")
        ver("bajo 7 horas sí", d2.0.map { abs($0 - 90) < 1 } == true, "\(d2)")
        ver("dormir de más no se guarda, pero paga", d3.0.map { abs($0 - 60) < 1 } == true && d4.0.map { abs($0 - 30) < 1 } == true, "\(d3) \(d4)")
        // Edad corporal.
        ver("años desde el riesgo", abs(Edad.anos(1.1) - 0.953) < 0.001 && abs(Edad.porPunto - 0.398) < 0.001)
        let vv = Edad.vo2(41, meses: 6, edad: 25)
        ver("VO₂ máx. antiguo cuenta en parte", abs(vv.bruto - 2.785) < 0.01 && vv.anos > 0.7 * vv.bruto && vv.anos < 0.78 * vv.bruto && vv.error > 2.1 && vv.error < 2.4 && Edad.percentil(48, 25) == 50 && abs(Edad.percentil(44.05, 25) - 37.5) < 0.01, "\(vv)")
        ver("fuerza con tope", abs(Edad.fuerza(90) + 0.83) < 0.01 && Edad.fuerza(45) == Edad.fuerza(300) && Edad.fuerza(0) > 0.5)
        ver("pasos", abs(Edad.pasos(5801) - 0.426) < 0.01 && Edad.pasos(6800) == 0 && Edad.pasos(1000) == 1.5 && Edad.pasos(20000) == -1.5, F.n(Edad.pasos(5801), 2))
        ver("actividad, reposo y horas", Edad.actividad(150) < -1 && Edad.actividad(600) == Edad.actividad(150) && Edad.reposo(65) == 0 && abs(Edad.reposo(75) - 0.86) < 0.01 && Edad.horas(9) == 0 && abs(Edad.horas(6) - 0.58) < 0.01)
        let parejo = (1...10).map { noche(20261200 + $0, 0, 8) }, corrido = (1...10).map { noche(20261200 + $0, Double($0 % 2) * 2, 8) }
        ver("índice de regularidad", Edad.sri(parejo)?.valor == 100 && Edad.sri(parejo)?.pares == 9 && abs((Edad.sri(corrido)?.valor ?? 0) - 66.7) < 0.1 && Edad.sri([]) == nil, "\(Edad.sri(corrido)?.valor ?? -1)")
        let ed = r.edad!
        ver("edad con rango", ed.bajo! < ed.estimada && ed.estimada < ed.alto! && abs(ed.factores.reduce(ed.real) { $0 + $1.anos } - ed.estimada) < 1e-9 && ed.ritmo != nil && ed.pausa == nil, "\(ed.rango), \(ed.titular), \(F.n(ed.estimada, 1)): " + ed.factores.map { "\($0.nombre) \(F.signo($0.anos, 1)) \($0.detalle)" }.joined(separator: "; "))
        var g2 = x.1; g2.recesos = [Receso(desde: 20261212, hasta: nil, motivo: "x")]
        let er = Motor(datos: x.0, registro: g2, sesiones: x.2, ahora: ahora).calcular().edad!
        ver("en receso el ritmo se detiene", er.pausa == true && er.ritmo == nil, "\(er.rango)")
        var poco = x.0; let c30 = Cal.inicio(20261101)
        poco.vo2 = []; poco.pulso = poco.pulso.filter { $0.t > c30 && Cal.dia($0.t) % 3 == 0 }; poco.reposo = []; poco.sueno = []
        let ep = Motor(datos: poco, registro: x.1, sesiones: x.2, ahora: ahora).calcular().edad
        ver("sin reloj no castiga, solo ensancha", ep.map { q in Set(["VO₂ máx.", "Actividad", "Pulso en reposo", "Horas de sueño"]).isSubset(of: Set((q.fuera ?? []).map(\.nombre))) && q.alto! - q.bajo! > ed.alto! - ed.bajo! } == true, ep.map { "\($0.rango): \($0.faltan)" } ?? "nulo")
        // Aportes a la recuperación.
        let conA = r.dias.filter { $0.recuperacion != nil }
        ver("los aportes suman la recuperación", conA.allSatisfy { d in let q = d.aportes ?? []; return !q.isEmpty && abs(q.reduce(Aportes.normal) { $0 + $1.puntos } - d.recuperacion!) < 0.01 && abs(q.reduce(0) { $0 + $1.peso } - 1) < 1e-9 && Aportes.enteros(q, recuperacion: d.recuperacion!).reduce(60, +) == Int(d.recuperacion!.rounded()) }, conA.last.map { "\(F.n($0.recuperacion!)): " + $0.aportes!.map { "\($0.nombre) \(F.signo($0.puntos))" }.joined(separator: ", ") } ?? "")
        let conP = conA.map { ($0, ParteRecuperacion.lista($0)) }
        ver("cada parte cuadra con el puntaje", conP.allSatisfy { d, q in q.count == 3 && q.reduce(60) { $0 + $1.puntos } == Int(d.recuperacion!.rounded()) && abs(q.reduce(0) { $0 + $1.pesoNormal } - 1) < 1e-9 && abs(q.reduce(0) { $0 + ($1.peso ?? 0) } - 1) < 1e-9 && q.allSatisfy { !$0.explica.isEmpty && !$0.breve.isEmpty } },
            conP.last!.1.map { "\($0.nombre) \(F.signo(Double($0.puntos))) \($0.breve): \($0.frase)" }.joined(separator: "; "))
        ver("la barra termina en el puntaje", conP.allSatisfy { d, q in let t = TramoBarra.lista(q); return t[0].b == 60 && t.dropFirst().reduce(60) { $0 + $1.puntos } == Int(d.recuperacion!.rounded()) && t.allSatisfy { $0.a <= $0.b } })
        var nuevo = x.0; nuevo.pulso = nuevo.pulso.filter { $0.t > Cal.inicio(20261222) - 6 * 3600 }; nuevo.reposo = []
        let dn = Motor(datos: nuevo, registro: x.1, sesiones: x.2, ahora: ahora).calcular().hoy!, pn = ParteRecuperacion.lista(dn)
        ver("dice cuándo el pulso no cuenta", pn.count == 3 && !pn[1].cuenta && pn[1].puntos == 0 && (dn.pulsoFaltan ?? 0) > 0 && pn[1].breve.hasPrefix("Falta"), "\(pn.map { "\($0.corto) \($0.breve) \($0.peso.map { F.n($0 * 100) } ?? "no")" }), \(F.n(dn.recuperacion ?? -1))")
        ver("frase de la recuperación", ParteRecuperacion.titular(77).clave == "17 puntos sobre" && ParteRecuperacion.titular(59).clave == "1 punto bajo" && ParteRecuperacion.titular(60).clave == "un día normal")
        let fi = Ficha.todas(ed, maximo: 191) + Ficha.todas(ep, maximo: 191)
        ver("todas las fichas completas", fi.allSatisfy { !$0.pasos.isEmpty && !$0.propio.isEmpty && !$0.resumen.isEmpty && ($0.id == "ritmo" || !$0.estudios.isEmpty) && $0.estudios.allSatisfy { $0.url.hasPrefix("https://") && URL(string: $0.url) != nil } } && Set(Ficha.todas(ed, maximo: 191).map(\.id)).count == Ficha.todas(ed, maximo: 191).count, "\(fi.count)")
        let es = DatoEstado.lista(r, x.1, x.0, x.2, hoy: 20261224, ahora: ahora)
        ver("estado de los datos", es.map(\.nombre).prefix(5) == ["Noche", "HRV", "Pulso en reposo", "VO₂ máx.", "Reloj puesto"] && es.first?.estado == .completado, es.map { "\($0.nombre): \($0.detalle)" }.joined(separator: "; "))
        ver("8 horas son el 100 %", Noche(a: 0, b: 28800, despierto: [], origen: .salud, minutos: 480, eficiencia: 1).suficiencia == 1)
    }
    ver("archivo ajeno se rechaza", (try? Hevy.leer(Data("hola,chao\n1,2\n".utf8))) == nil)
    let lat = stride(from: 0.0, to: 40, by: 1).map { $0 + (Int($0) % 2 == 0 ? 0 : 0.02) }
    ver("RMSSD", abs((RMSSD.calcular(lat, cortes: lat.map { _ in false }) ?? 0) - 40) < 0.5, "\(RMSSD.calcular(lat, cortes: lat.map { _ in false }) ?? 0)")
    ver("esfuerzo crece y no pasa de 21", Motor.esfuerzo(0) == 0 && Motor.esfuerzo(60) < Motor.esfuerzo(200) && Motor.esfuerzo(9999) == 21)

    var c = DateComponents(); (c.year, c.month, c.day, c.hour, c.minute) = (2026, 12, 24, 21, 40)
    let ahora = Cal.c.date(from: c)!.timeIntervalSince1970
    let (d, r, s) = Demo.crear(ahora)
    let t0 = Date()
    let res = Motor(datos: d, registro: r, sesiones: s, ahora: ahora).calcular()
    print("demo en", F.n(-t0.timeIntervalSinceNow, 2), "s")
    mostrar(res, 8)
    let rec = res.dias.compactMap(\.recuperacion)
    ver("recuperación casi todos los días", rec.count > 110, "\(rec.count)")
    ver("recuperación centrada", (45...80).contains(Est.mediana(rec)), F.n(Est.mediana(rec)))
    // Primera noche: solo hay pulso desde poco antes de dormir hasta poco después de despertar.
    var hechas = 0, bien = 0
    for x in res.dias.suffix(40) {
        guard let n = x.noche, n.origen == .detectado else { continue }
        var q = Datos()
        q.pulso = d.pulso.filter { $0.t > n.a - 1800 && $0.t < n.b + 1200 }
        q.pasos = d.pasos.filter { $0.b > n.a - 1800 && $0.a < n.b + 1200 }
        hechas += 1
        if let h = DetectorSueno.detectar(x.dia, q, hasta: n.b + 1200), abs(h.a - n.a) <= 3600, abs(h.b - n.b) <= 3600 { bien += 1 }
    }
    // Una lectura disparada al despertar no puede mandar sobre toda la noche.
    if let x = res.dias.last(where: { $0.noche?.origen == .detectado && $0.recuperacion != nil }), let n = x.noche {
        var q = d
        let v = x.hrv!.valor
        q.hrv.removeAll { $0.t > n.a && $0.t < n.b + 4000 }
        for k in 1...5 { q.hrv.append(LecturaHRV(t: n.a + Double(k) * 4000, sdnn: v, rmssd: v)) }
        for w in [v * 4, 400] {
            var p = q
            p.hrv.append(LecturaHRV(t: n.b + 900, sdnn: w, rmssd: w))
            p.ordenar()
            let y = Motor(datos: p, registro: r, sesiones: s, ahora: ahora).calcular().dias.first { $0.dia == x.dia }!
            ver("lectura disparada no manda (\(F.n(w)))", !y.hrvMatinal && y.hrvNoche == true && abs(y.hrv!.valor - v) < 3 && y.horaRespiro == n.b + 900 && Textos.respiro(y) != nil, Textos.respiro(y) ?? "")
        }
        // Con el reloj puesto toda la noche, pero sin reconocerla, la de las 5 no es la de la mañana.
        var p = q
        let ini = Cal.inicio(x.dia)
        p.pulso = p.pulso.filter { $0.t < ini - 6 * 3600 } + stride(from: ini - 6 * 3600, to: ini + 14 * 3600, by: 300).enumerated().map { Muestra(t: $1, v: $0 % 2 == 0 ? 75 : 115) }
        p.hrv.removeAll { $0.t > ini && $0.t < ini + 14 * 3600 }
        p.pasos += stride(from: ini - 6 * 3600, to: ini + 14 * 3600, by: 600).map { Tramo(a: $0, b: $0 + 500, v: 200) }
        for h in [2.0, 3, 4, 5.2, 7, 10.2] { p.hrv.append(LecturaHRV(t: ini + h * 3600, sdnn: v, rmssd: v)) }
        p.ordenar()
        let y = Motor(datos: p, registro: r, sesiones: s, ahora: ahora).calcular().dias.first { $0.dia == x.dia }!
        ver("la lectura de las 05:13 no es la de despertar", y.noche == nil && !y.hrvMatinal && y.hrvNoche == true && y.recuperacion != nil, "noche \(y.noche != nil) matinal \(y.hrvMatinal)")
    }
    // Meses usando el reloj solo para el gimnasio y hoy la primera noche: esos días no son mañanas para comparar.
    if let x = res.dias.last(where: { $0.noche?.origen == .detectado }), let n = x.noche {
        var p = Datos()
        for k in 1...40 {
            let t = Cal.inicio(Cal.sumar(x.dia, -2 * k)) + 11.5 * 3600
            p.pulso += (0..<30).map { Muestra(t: t + Double($0) * 120, v: 95) }
            p.hrv.append(LecturaHRV(t: t + 900, sdnn: 38 + Double(k % 7) * 3, rmssd: 38 + Double(k % 7) * 3))
        }
        p.sueno = [Tramo(a: n.a, b: n.b, v: 1)]
        for h in 1...6 { p.hrv.append(LecturaHRV(t: n.a + Double(h) * 3600, sdnn: 62, rmssd: 62)) }
        p.hrv.append(LecturaHRV(t: n.b + 900, sdnn: 203, rmssd: 79))
        p.atencion = [Tramo(a: n.b + 880, b: n.b + 950, v: 1)]
        p.ordenar()
        let y = Motor(datos: p, registro: Registro(), sesiones: [], ahora: n.b + 5000).calcular().dias.first { $0.dia == x.dia }!
        // En la tarde Salud entrega su pulso en reposo, medido despierto: no debe mover lo de la mañana.
        for k in 0...12 { p.reposo.append(Muestra(t: Cal.inicio(Cal.sumar(x.dia, -2 * k)) + 3600, v: k == 0 ? 61 : 60 + Double(k % 6) * 2)) }
        p.pulso += stride(from: n.a, to: n.b, by: 300).map { Muestra(t: $0, v: 52) }
        p.ordenar()
        let sinSalud = { var q = p; q.reposo.removeAll { $0.t >= Cal.inicio(x.dia) }; return q }()
        func rec(_ q: Datos) -> ResumenDia { Motor(datos: q, registro: Registro(), sesiones: [], ahora: n.b + 5000).calcular().dias.first { $0.dia == x.dia }! }
        let antes = rec(sinSalud), despues = rec(p)
        ver("el puntaje no cambia en la tarde", antes.recuperacion != nil && antes.recuperacion == despues.recuperacion && antes.reposo?.valor == despues.reposo?.valor && despues.reposo!.valor < 56,
            "\(F.n(antes.recuperacion ?? 0)) y \(F.n(despues.recuperacion ?? 0)), pulso \(F.n(despues.reposo?.valor ?? 0))")
        ver("el gimnasio no cuenta como mañana", !y.hrvMatinal && y.hrvNoche == true && y.hrv?.rango == nil && y.mananas == 1 && y.diasBase == 1 && (50...85).contains(y.recuperacion ?? 0),
            "rec \(F.n(y.recuperacion ?? 0)) días \(y.diasBase). \(Textos.respiro(y) ?? "sin Respirar"). \(Textos.recuperacion(y))")
    }
    // Ratos inquietos y signos
    if let x = res.dias.last(where: { $0.noche?.origen == .detectado }), let n = x.noche {
        var p = d
        p.pulso.removeAll { $0.t >= n.a && $0.t <= n.b }
        p.pasos.removeAll { $0.b >= n.a && $0.a <= n.b }
        p.sueno = [Tramo(a: n.a, b: n.b, v: 1)]
        for t in stride(from: n.a, to: n.b, by: 300) {
            let k = t - n.a
            p.pulso.append(Muestra(t: t, v: (7200...7500).contains(k) || (14400...14700).contains(k) ? 68 : k < 600 ? 72 : 52))
        }
        p.pasos.append(Tramo(a: n.a + 14450, b: n.a + 14600, v: 22))
        func noche(_ q: Datos) -> ResumenDia { var q = q; q.ordenar(); return Motor(datos: q, registro: r, sesiones: s, ahora: ahora).calcular().dias.first { $0.dia == x.dia }! }
        let y = noche(p), q = y.noche?.inquietos ?? []
        ver("ratos inquietos", q.count == 2 && q.first?.a == n.a + 7200 && q.first?.posibleDespertar == false && q.last?.posibleDespertar == true, y.noche.flatMap(Textos.inquietos) ?? "")
        ver("los ratos no bajan el puntaje", y.noche?.minutos == noche({ var z = p; z.pulso = z.pulso.map { m in m.t > n.a && m.t < n.b ? Muestra(t: m.t, v: 52) : m }; z.pasos.removeAll { $0.a > n.a && $0.b < n.b }; return z }()).noche?.minutos)
        // Lo que la persona recuerda cuenta en las horas y calibra las marcas.
        var rd = r
        rd.despertares = [x.dia: [Despertar(t: n.a + 7350, respuesta: .si, minutos: 30), Despertar(t: n.a + 14550, respuesta: .nose), Despertar(t: n.a + 20000, respuesta: .si, minutos: 15, agregado: true)]]
        p.ordenar()
        let con = Motor(datos: p, registro: rd, sesiones: s, ahora: ahora).calcular(), nc = con.dias.first { $0.dia == x.dia }!.noche!
        ver("los despertares confirmados descuentan", abs(y.noche!.minutos - nc.minutos - 45) < 0.1 && nc.despierto.count == y.noche!.despierto.count + 2 && nc.puntaje < y.noche!.puntaje && nc.inquietos == y.noche!.inquietos,
            "\(F.duracion(y.noche!.minutos)) a \(F.duracion(nc.minutos)). \(Textos.aciertos(con.aciertos!, con.subida!) ?? "")")
        var pq = Datos(), rq = Registro()
        for k in 0..<16 {
            let a = Cal.inicio(Cal.sumar(x.dia, -k)) + 3600, dk = Cal.sumar(x.dia, -k)
            pq.sueno.append(Tramo(a: a, b: a + 8 * 3600, v: 1))
            for t in stride(from: a, to: a + 8 * 3600, by: 300) { let q = t - a; pq.pulso.append(Muestra(t: t, v: q == 7200 ? 62 : q == 18000 ? 70 : 50)) }
            rq.despertares = (rq.despertares ?? [:]).merging([dk: [Despertar(t: a + 7200, respuesta: .no), Despertar(t: a + 18000, respuesta: .si, minutos: 5)]]) { $1 }
        }
        pq.ordenar()
        let aj = Motor(datos: pq, registro: rq, sesiones: [], ahora: ahora).calcular()
        ver("la regla se ajusta con 14 noches", aj.subida == 13 && aj.aciertos?.ajustado == true && aj.dias.first { $0.dia == x.dia }?.noche?.inquietos?.count == 1, "\(F.n(aj.subida ?? 0)). \(Textos.aciertos(aj.aciertos!, aj.subida!) ?? "")")
        rq.despertares = rq.despertares!.filter { $0.key > Cal.sumar(x.dia, -10) }
        ver("antes de 14 noches no cambia", Motor(datos: pq, registro: rq, sesiones: [], ahora: ahora).calcular().subida == Inquietud.subida)
        ver("signos normales sin aviso", !y.signosAlerta && (y.signos?.count ?? 0) >= 3 && y.signos!.allSatisfy { $0.z != nil }, (y.signos ?? []).map { "\($0.tipo.rawValue) \(F.n($0.valor, 1)) \(Textos.estado($0))" }.joined(separator: "; "))
        var w = p
        w.pulso = w.pulso.map { $0.t >= n.a && $0.t <= n.b ? Muestra(t: $0.t, v: $0.v + 18) : $0 }
        for i in w.hrv.indices where w.hrv[i].t >= n.a && w.hrv[i].t <= n.b { w.hrv[i].rmssd! *= 0.35; w.hrv[i].sdnn *= 0.35 }
        w.hrv.append(LecturaHRV(t: n.a + 9000, sdnn: 14, rmssd: 14))
        ver("dos signos de cansancio avisan", noche(w).signosAlerta, Textos.signos(noche(w)) ?? "")
        for i in w.hrv.indices where w.hrv[i].t >= n.a && w.hrv[i].t <= n.b { w.hrv[i].rmssd! = 110; w.hrv[i].sdnn = 110 }
        ver("uno solo no avisa", !noche(w).signosAlerta, Textos.signos(noche(w)) ?? "")
    }
    ver("primera noche sin semana previa", hechas > 10 && bien * 10 >= hechas * 8, "\(bien) de \(hechas)")
    // Receso: sin meta ni consejos de entrenar, y al volver se compara con los días activos.
    let hoyDemo = Cal.dia(ahora)
    var rr = r
    rr.recesos = [Receso(desde: Cal.sumar(hoyDemo, -12), hasta: nil, motivo: "lesión")]
    rr.notas = [Nota(dia: hoyDemo, texto: "Trabajo de noche los jueves")]
    let enPausa = Motor(datos: d, registro: rr, sesiones: s, ahora: ahora).calcular()
    let hh = enPausa.hoy!, tx = Textos.contexto(enPausa, rr, s)
    ver("receso sin meta ni entrenar", hh.meta == nil && hh.receso == "lesión" && !Textos.recuperacion(hh).contains("entren") && !Textos.esfuerzo(hh).contains("faltan") && !Diario.semana(enPausa, rr, hoyDemo).contains { $0.id == "entrenar" }, Textos.recuperacion(hh))
    ver("el coach sabe del receso y las notas", tx.contains("Receso deportivo: lesión, día 13") && tx.contains("jueves"), tx.split(separator: "\n").dropFirst(2).prefix(3).joined(separator: " | "))
    rr.notasAlCoach = false
    ver("las notas se pueden dejar fuera", !Textos.contexto(enPausa, rr, s).contains("jueves"))
    rr.recesos = [Receso(desde: Cal.sumar(hoyDemo, -40), hasta: Cal.sumar(hoyDemo, -1), motivo: "")]
    var dd = d
    let corte = Cal.inicio(Cal.sumar(hoyDemo, -40)), hoy0 = Cal.inicio(hoyDemo)
    for i in dd.hrv.indices where dd.hrv[i].t > corte && dd.hrv[i].t < hoy0 { dd.hrv[i].rmssd! *= 0.6; dd.hrv[i].sdnn *= 0.6 }
    let con = Motor(datos: dd, registro: rr, sesiones: s, ahora: ahora).calcular().hoy!, sin = Motor(datos: dd, registro: r, sesiones: s, ahora: ahora).calcular().hoy!
    ver("al volver se compara con los días activos", con.hrv!.rango!.bajo > sin.hrv!.rango!.bajo * 1.15 && con.meta != nil, "\(F.n(con.hrv!.rango!.bajo)) contra \(F.n(sin.hrv!.rango!.bajo))")
    let viejo = Data(#"{"habitos":{},"horarios":{},"siestas":{},"metas":{"dormir":5,"pantalla":4,"entrenar":4,"creatina":7},"mancuernas":{}}"#.utf8)
    ver("lee el diario de la versión anterior", (try? JSONDecoder().decode(Registro.self, from: viejo)) != nil)
    ver("estrés de la semana", res.dias.suffix(6).allSatisfy { $0.estresMedio != nil }, res.dias.suffix(7).map { F.n($0.estresMedio ?? -1, 1) }.joined(separator: " "))
    let todos: Set<String> = ["respirar", "cargar", "dormir", "diario", "renovar"]
    let pl = Plan.crear(res, encendidos: todos, vence: ahora + 7 * 86400, ahora: ahora)
    func cu(_ q: [Plan.Item], _ i: String) -> String { q.first { $0.id == i }.map { "\(Cal.dia($0.t)) \(F.hora($0.t))" } ?? "no" }
    let horas = ["respirar-1", "cargar-1", "dormir-1", "diario-0", "diario-1", "renovar-2"].map { "\($0) \(cu(pl, $0))" }.joined(separator: ", ")
    ver("avisos a la hora que toca", cu(pl, "dormir-0") == "no" && cu(pl, "dormir-1").hasPrefix("20261225 00:") && cu(pl, "cargar-1").hasPrefix("20261224 2") && cu(pl, "respirar-0") == "no"
        && pl.first { $0.id == "respirar-1" }.map { abs($0.t - (Cal.inicio(20261225) - 6 * 3600 + (res.habitualDespertar ?? 0) * 60)) < 1 } == true && cu(pl, "diario-0") == "no" && cu(pl, "diario-1") == "20261225 21:30" && cu(pl, "renovar-2") == "20261229 12:00" && Set(pl.map(\.id)).isSubset(of: Set(Plan.ids)), horas)
    let pl0 = Plan.crear(nil, encendidos: todos, vence: nil, ahora: ahora)
    ver("avisos sin historia", cu(pl0, "respirar-1") == "20261225 10:00" && cu(pl0, "cargar-0") == "no" && cu(pl0, "cargar-1") == "20261224 23:00" && cu(pl0, "dormir-1") == "no")
    ver("hora de respirar elegida", cu(Plan.crear(res, encendidos: ["respirar"], despertar: 8 * 60 + 30, vence: nil, ahora: ahora), "respirar-1") == "20261225 08:30")
    let tarde = Cal.inicio(hoyDemo) + 20 * 3600
    var rh = r
    rh.habitos[hoyDemo] = Habitos(alcohol: false, cafeina: 1, pantalla: 0, creatina: true)
    ver("diario solo si falta", cu(Plan.crear(res, rh, encendidos: todos, vence: nil, ahora: tarde), "diario-0") == "20261224 21:30")
    rh.apagados = [.suplementos]
    ver("al apagar un hábito el diario queda completo", rh.completo(hoyDemo) && rh.anotados(hoyDemo) == 3 && cu(Plan.crear(res, rh, encendidos: todos, vence: nil, ahora: tarde), "diario-0") == "no"
        && !Diario.impacto(res, rh).listos.contains { $0.nombre == "Suplementos" } && !Diario.impacto(res, rh).faltan.contains { $0.nombre == "Suplementos" })
    rh.recordatorios = ["creatina": 20 * 60 + 30, "cafeina": 21 * 60, "suplementos": 21 * 60]
    func pedir() -> [Plan.Item] { Plan.crear(res, rh, encendidos: [], vence: nil, ahora: tarde) }
    ver("sin aviso si ya está anotado", cu(pedir(), "habito-creatina-0") == "no" && cu(pedir(), "habito-cafeina-0") == "no" && cu(pedir(), "habito-creatina-1") == "20261225 20:30" && cu(pedir(), "habito-suplementos-1") == "no")
    rh.habitos[hoyDemo] = Habitos(creatina: false)
    ver("la creatina avisa hasta marcar que sí", cu(pedir(), "habito-creatina-0") == "20261224 20:30" && cu(pedir(), "habito-cafeina-0") == "20261224 21:00")
    rh.recordatorios = Dictionary(uniqueKeysWithValues: Habito.allCases.map { ($0.rawValue, 1300) }); rh.apagados = nil
    ver("avisos bajo el tope de 64", Plan.crear(res, rh, encendidos: todos, vence: ahora + 5 * 86400, ahora: tarde - 72000).count < 64)
    func nn(_ m: Double) -> String { Textos.metaSueno(Noche(a: 0, b: m * 60, despierto: [], origen: .salud, minutos: m, eficiencia: 1)) }
    ver("meta de sueño", nn(370) == "Te faltaron 1 h 50 min" && nn(478) == "Completaste tu noche" && nn(540) == "1 h más de lo que necesitabas")
    let im = Diario.impacto(res, r)
    for i in im.listos { print("    impacto", i.nombre, F.signo(i.diferencia, 1), i.con, i.claro ? "claro" : "") }
    ver("el alcohol baja la recuperación", (im.listos.first { $0.nombre == "Alcohol" }?.diferencia ?? 0) < -5)
    // Tragos.
    var hv = try JSONDecoder().decode(Habitos.self, from: Data(#"{"alcohol":true,"cafeina":1}"#.utf8))
    ver("el diario antiguo se conserva", hv.alcohol == true && hv.tragos == nil && hv.anotado(.alcohol))
    hv.anotar(tragos: 3); let tres = hv; hv.anotar(tragos: 0)
    ver("los tragos y el sí o no van juntos", tres.alcohol == true && tres.tragos == 3 && hv.alcohol == false && hv.tragos == 0 && hv.cafeina == 1)
    var rn = Registro()
    rn.habitos = [20261201: Habitos(creatina: true), 20261210: Habitos(alcohol: true)]
    ver("sin anotar es que no tomó", rn.tomo(20261205) == false && rn.tomo(20261210) == true && rn.tomo(20261120) == nil && Registro().tomo(20261205) == nil && !rn.porAnotar.contains(.alcohol))
    var r0 = r; r0.habitos[Cal.sumar(hoyDemo, -1)]?.alcohol = nil
    ver("sin alcohol no aparece en lo que influye", res.hoy.map { x in !Diario.influencias(res, r0, x).contains { $0.tipo == .alcohol } } == true)
    ver("sin tragos anotados no aparece", Diario.tragos(res, r) == nil)
    var rt = r
    let peores = res.dias.suffix(88).filter { $0.recuperacion != nil }.sorted { $0.recuperacion! < $1.recuperacion! }
    for (i, x) in peores.enumerated() { rt.habitos[Cal.sumar(x.dia, -1), default: Habitos()].anotar(tragos: i < 6 ? 6 : i < 13 ? 3 : i < 16 ? 1 : 0) }
    let tr = Diario.tragos(res, rt)!
    ver("impacto por tragos", tr.grupos.map(\.noches) == [3, 7, 6] && tr.grupos[0].diferencia == nil && tr.listos.count == 2 && tr.grupos[2].diferencia! < tr.grupos[1].diferencia! && tr.titular == "Mientras más tragos, peor amaneces.",
        tr.grupos.map { "\($0.nombre): \($0.noches) noches, \($0.diferencia.map { F.signo($0) } ?? "-") pts, \($0.pulso.map { F.signo($0) } ?? "-") lpm, \($0.hrv.map { F.signo($0) } ?? "-") ms" }.joined(separator: "; "))
    ver("los tragos no cambian la recuperación", Motor(datos: d, registro: rt, sesiones: s, ahora: ahora).calcular().hoy?.recuperacion == res.hoy?.recuperacion)
    let conTragos = String(decoding: try JSONEncoder().encode(EnvioDomo(res, rt, hoy: hoyDemo)), as: UTF8.self)
    ver("los tragos no van a Domo", !conTragos.contains("tragos") && !conTragos.contains("ultimaTaza") && !conTragos.contains("reloj") && !conTragos.contains("\"salida\"]"))
    // Lo que se anota en el reloj llega por Salud.
    var rw = Registro()
    let ay = Cal.sumar(hoyDemo, -1), m0 = Cal.inicio(ay)
    let trg = [Muestra(t: m0 + 22 * 3600, v: 2), Muestra(t: m0 + 25.5 * 3600, v: 1)], caf = [Muestra(t: m0 + 9 * 3600, v: 214), Muestra(t: m0 + 15.5 * 3600, v: 107)]
    rw.habitos[ay] = Habitos(creatina: true)
    let cambio = rw.sumarReloj(tragos: trg, cafeina: caf, desde: ay), otra = rw.sumarReloj(tragos: trg, cafeina: caf, desde: ay)
    let hw = rw.habitos[ay]!
    ver("lo del reloj se suma una sola vez", cambio && !otra && hw.tragos == 3 && hw.alcohol == true && hw.cafeina == 3 && hw.ultimaTaza == 930 && hw.creatina == true && rw.habitos.count == 1, "\(hw)")
    rw.habitos[ay]!.anotar(tragos: 5)
    rw.sumarReloj(tragos: trg + [Muestra(t: m0 + 26 * 3600, v: 1)], cafeina: caf, desde: ay)
    ver("lo corregido a mano se respeta", rw.habitos[ay]!.tragos == 6)
    rw.sumarReloj(tragos: [], cafeina: [], desde: ay)
    ver("sin permiso no se borra nada", rw.habitos[ay]!.tragos == 6 && rw.habitos[ay]!.cafeina == 3)
    rw.sumarReloj(tragos: trg, cafeina: [caf[0]], desde: ay)
    ver("borrar en el reloj resta", rw.habitos[ay]!.tragos == 5 && rw.habitos[ay]!.cafeina == 2 && rw.habitos[ay]!.ultimaTaza == 540)
    // Salida ya no se anota, pero los diarios y ajustes antiguos se siguen leyendo.
    let apagadosAntes = try JSONDecoder().decode([Habito].self, from: Data(#"["salida","creatina"]"#.utf8))
    var rv = r; rv.apagados = apagadosAntes
    ver("salida ya no se sigue", apagadosAntes.count == 2 && !r.seguidos.contains(.salida) && rv.seguidos == [.alcohol, .cafeina, .pantalla, .suplementos] && Plan.ids.contains("habito-salida-0"))
    let nombres = (im.listos + []).map(\.nombre)
    ver("dormir tarde sale solo", nombres.contains(Diario.dormirTarde) && nombres.contains(Diario.cafeCerca) && !nombres.contains("Salida de noche"), nombres.joined(separator: ", "))
    if let hx = res.hoy, let nx = hx.noche {
        var ri = rt
        func cafe(_ n: Int?, _ antes: Double?) -> String {
            ri.habitos[ay] = Habitos(cafeina: n, ultimaTaza: antes.map { Int((nx.a - m0) / 60 - $0 * 60) }); ri.habitos[ay]!.anotar(tragos: 6)
            return Diario.influencias(res, ri, hx).first { $0.tipo == .cafeina }?.texto ?? ""
        }
        ver("café según la hora", cafe(3, 15).contains("no debería") && cafe(3, 10).contains("no debería") && cafe(5, 10).contains("todavía puede") && cafe(1, 5).contains("no coinciden") && cafe(3, 5).contains("profundo") && cafe(2, nil).contains("Pon la hora") && cafe(0, nil).contains("no tomaste") && cafe(nil, nil).contains("Anótala"), cafe(3, 15))
        let inf = Diario.influencias(res, ri, hx)
        ver("qué pudo influir", inf.map(\.tipo) == [.alcohol, .dormir, .cafeina] && inf[0].valor == "6 tragos" && inf[0].texto.contains("puntos más abajo") && !inf[1].texto.contains("faltan"), inf.map { "\($0.nombre) \($0.valor): \($0.texto) \($0.noches)" }.joined(separator: " | "))
    }
    ver("café tarde contra la hora habitual", Diario.tomoTarde(Habitos(cafeina: 2, ultimaTaza: 1050), habitual: 420) == true && Diario.tomoTarde(Habitos(cafeina: 3, ultimaTaza: 600), habitual: 420) == false && Diario.tomoTarde(Habitos(cafeina: 0), habitual: nil) == false && Diario.tomoTarde(Habitos(cafeina: 2), habitual: 420) == nil && (im.listos.first { $0.nombre == Diario.cafeCerca }?.claro != true))
    var dm = d; dm.medidas = (0..<20).map { Muestra(t: Cal.inicio(Cal.sumar(hoyDemo, -$0)) + 9.5 * 3600, v: 58 + Double($0 % 3)) }; dm.ordenar()
    let rm = Motor(datos: dm, registro: r, sesiones: s, ahora: ahora).calcular()
    ver("la medición del reloj solo informa", rm.hoy?.medida?.valor == 58 && rm.hoy?.medida?.rango != nil && rm.hoy?.recuperacion == res.hoy?.recuperacion)
    var rd = r
    rd.habitos[hoyDemo] = Habitos(alcohol: false, cafeina: 1, pantalla: 20, creatina: true)
    rd.apagados = [.suplementos]
    rd.notas = [Nota(dia: hoyDemo, texto: "secreto")]
    let env = EnvioDomo(res, rd, hoy: hoyDemo), envio = String(decoding: try JSONEncoder().encode(env), as: UTF8.self)
    let ultimo = env.dias.last!, dormido: Int? = res.hoy?.noche.map { Int($0.minutos.rounded()) }
    let anotado = ultimo.creatina == true && ultimo.suplementos == nil && ultimo.cafeina == 1 && ultimo.pantalla == 20 && ultimo.alcohol == false
    ver("a Domo va hoy con lo anotado", ultimo.fecha == "2026-12-24" && anotado && ultimo.sueno == dormido)
    ver("a Domo no va lo que no sigues", env.dias.count <= EnvioDomo.ventana && !env.seguidos.contains("suplementos"))
    let campos = Set(Mirror(reflecting: env).children.compactMap(\.label)), porDia = Set(Mirror(reflecting: ultimo).children.compactMap(\.label))
    let acordado: Set<String> = ["fecha", "sueno", "entreno", "receso", "creatina", "suplementos", "alcohol", "salida", "cafeina", "pantalla"]
    ver("a Domo solo va lo acordado", campos == ["necesidad", "despierta", "seguidos", "metaEntrenar", "dias"] && porDia == acordado && !envio.contains("secreto"))
    ver("a Domo va la hora de despertar desde la medianoche", env.despierta == res.habitualDespertar.map { (Int($0.rounded()) + 1080) % 1440 } && (240...900).contains(env.necesidad), "\(env.despierta ?? -1), \(env.necesidad)")
    ver("sin datos solo va hoy", EnvioDomo(Resultado(), Registro(), hoy: hoyDemo).dias.map(\.fecha) == ["2026-12-24"])
    ver("sin datos no se cae", Motor(datos: Datos(), registro: Registro(), sesiones: [], ahora: ahora).calcular().hoy?.recuperacion == nil)
    let j = try JSONDecoder().decode(Resultado.self, from: JSONEncoder().encode(res))
    ver("se puede guardar", j.dias.count == res.dias.count)
    print(Textos.contexto(res, r, s).split(separator: "\n").suffix(2).joined(separator: "\n"))
    print(fallas == 0 ? "TODO BIEN" : "\(fallas) FALLAS")
    exit(fallas == 0 ? 0 : 1)
}

var d = Datos()
let dir = args[1]
d.pulso = leer(dir, "pulso").map { Muestra(t: $0[0], v: $0[1]) }
d.hrv = leer(dir, "hrv").map { LecturaHRV(t: $0[0], sdnn: $0[1], rmssd: $0[2].isNaN ? nil : $0[2]) }
d.reposo = leer(dir, "reposo").map { Muestra(t: $0[0], v: $0[1]) }
d.respiracion = leer(dir, "respiracion").map { Muestra(t: $0[0], v: $0[1]) }
d.vo2 = leer(dir, "vo2").map { Muestra(t: $0[0], v: $0[1]) }
d.masaMagra = leer(dir, "magra").map { Muestra(t: $0[0], v: $0[1]) }
d.altura = leer(dir, "altura").last?[0]
d.pasos = leer(dir, "pasos").map { Tramo(a: $0[0], b: $0[1], v: $0[2]) }
d.energia = leer(dir, "energia").map { Tramo(a: $0[0], b: $0[1], v: $0[2]) }
d.sueno = leer(dir, "sueno").map { Tramo(a: $0[0], b: $0[1], v: 1) }
d.entrenos = leer(dir, "entrenos").map { Entreno(a: $0[0], b: $0[1], nombre: "Entreno", fuerza: $0[2] == 1) }
d.ordenar()

if args.count > 2, args[2] == "sueno" {
    // Compara el detector con las noches que registró el Watch.
    var noches: [(Dia, Double, Double)] = []
    let dias = Set(d.sueno.map { Cal.dia($0.b + 6 * 3600) }).sorted()
    for x in dias { if let n = DetectorSueno.deSalud(x, d) { noches.append((x, n.a, n.b)) } }
    print("noches", noches.count)
    for ctx in [0.0, 3, 7] { for k in [0.8, 0.9, 1.0, 1.1] { for h in [1, 2, 3] {
        var ea: [Double] = [], eb: [Double] = [], ed: [Double] = []
        for (x, a, b) in noches {
            guard let r = DetectorSueno.detectar(x, d, DetectorSueno.Ajuste(k: k, hueco: h, contexto: ctx)) else { continue }
            ea.append((r.a - a) / 60); eb.append((r.b - b) / 60); ed.append(((r.b - r.a) - (b - a)) / 60)
        }
        func f(_ x: [Double]) -> String { "\(F.n(Est.mediana(x)))/\(F.n(Est.mediana(x.map(abs))))/\(x.filter { abs($0) <= 60 }.count)" }
        // Lo mismo mirando solo hasta una hora después de despertar, como en la mañana.
        var em: [Double] = []
        for (x, a, b) in noches {
            guard let r = DetectorSueno.detectar(x, d, hasta: b + 3600, DetectorSueno.Ajuste(k: k, hueco: h, contexto: ctx)) else { continue }
            em.append(((r.b - r.a) - (b - a)) / 60)
        }
        print("ctx \(Int(ctx)) k \(k) hueco \(h): n \(ea.count) inicio \(f(ea)) fin \(f(eb)) dur \(f(ed)) | mañana n \(em.count) dur \(f(em))")
    } } }
    exit(0)
}

let partes = args.count > 2 ? args[2].split(separator: "-").compactMap { Int($0) } : [2026, 12, 24]
let ahora = Cal.inicio(partes[0] * 10000 + partes[1] * 100 + partes[2]) + 21.5 * 3600
for k in [\Datos.pulso, \.reposo, \.respiracion, \.vo2, \.masaMagra] { d[keyPath: k].removeAll { $0.t > ahora } }
d.hrv.removeAll { $0.t > ahora }
var ses: [Sesion] = []
if args.count > 3 { ses = try Hevy.leer(Data(contentsOf: URL(fileURLWithPath: args[3]))) }
var reg = Registro()
if args.count > 4 { reg.nacimiento = ahora - Double(args[4])! * 365.2425 * 86400 }
let t0 = Date()
let r = Motor(datos: d, registro: reg, sesiones: ses.filter { $0.a < ahora }, ahora: ahora).calcular()
print("calculado en", F.n(-t0.timeIntervalSinceNow, 2), "s")
mostrar(r, args.count > 5 ? Int(args[5])! : 14)
let rec = r.dias.compactMap(\.recuperacion)
if !rec.isEmpty { print("recuperación n", rec.count, "p10", F.n(Est.percentil(rec, 0.1)), "p50", F.n(Est.mediana(rec)), "p90", F.n(Est.percentil(rec, 0.9))) }
if !ses.isEmpty {
    print("sesiones", ses.count, "total", F.miles(ses.reduce(0) { $0 + $1.tonelaje(reg) }), "raras", ses.flatMap(\.series).filter(\.rara).count)
    for x in Hevy.dudas(ses, reg) { print("  duda", F.corto(Cal.dia(x.fecha)), x.ejercicio, F.n(x.peso, 1), "habitual", F.n(x.habitual, 1)) }
}
