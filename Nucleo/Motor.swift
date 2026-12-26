import Foundation

/// Calcula todo a partir de los datos de Salud. No guarda ni envía nada.
struct Motor {
    let datos: Datos
    let registro: Registro
    let sesiones: [Sesion]
    let ahora: Double
    var historia = 180

    static let necesidadBase = 480.0
    /// Mínimo recomendado para un adulto: la deuda parte recién bajo estas horas.
    static let sinDeuda = 420.0
    /// Menos días que esto y el puntaje se marca como "calibrando".
    static let diasCalibrar = 14
    static let mananasMinimas = 7
    static let diasEstres = 7
    static let diasMinimos = 5

    private var hoy: Dia { Cal.dia(ahora) }

    var edadReal: Double? {
        registro.nacimiento.map { (ahora - $0) / (365.2425 * 86400) }
    }

    var pulsoMaximo: Double {
        if let m = registro.pulsoMaximo { return Double(m) }
        let teorico = 208 - 0.7 * (edadReal ?? 30)
        // El quinto valor más alto: evita que una lectura mala fije el máximo.
        let altos = datos.pulso.map(\.v).sorted(by: >).prefix(5)
        return max(teorico, altos.count == 5 ? min(altos.last!, 215) : 0)
    }

    // MARK: Esfuerzo

    static func zona(_ pulso: Double, _ maximo: Double) -> Int {
        let f = pulso / maximo
        return f < 0.5 ? 0 : min(5, Int((f - 0.4) * 10 + 1e-9))
    }

    /// Minutos en cada zona (1 a 5) y minutos con alguna lectura cerca.
    func zonas(_ a: Double, _ b: Double, _ maximo: Double) -> (min: [Double], cubierto: Double) {
        var r = [0.0, 0, 0, 0, 0], cubierto = 0.0
        let q = datos.pulso.corte(a, b) { $0.t }
        for i in q.indices {
            let sig = i + 1 < q.endIndex ? q[i + 1].t : b
            let m = min(sig - q[i].t, 360) / 60
            cubierto += m
            let z = Motor.zona(q[i].v, maximo)
            if z > 0 { r[z - 1] += m }
        }
        return (r, cubierto)
    }

    static func carga(_ zonas: [Double]) -> Double {
        zonas.enumerated().reduce(0) { $0 + Double($1.offset + 1) * $1.element }
    }

    static func esfuerzo(_ carga: Double) -> Double {
        min(21, 21 * log(1 + max(0, carga) / 40) / log(1 + 900.0 / 40))
    }

    private func actividades(_ d: Dia, _ maximo: Double) -> (lista: [Actividad], extra: Double) {
        let a = Cal.inicio(d), b = Cal.inicio(Cal.sumar(d, 1))
        let calma = datos.reposo.last { $0.t < b }?.v ?? 60
        func cerrar(_ e: Entreno) -> Entreno {
            guard let f = Entrenos.cierre(e.a, e.b, datos.pulso, reposo: calma) else { return e }
            var x = e
            x.b = f
            x.abierto = true
            return x
        }
        let delDia = datos.entrenos.filter { $0.a >= a && $0.a < b && $0.b - $0.a >= 300 }.map(cerrar)
        var base = Entrenos.unir(delDia.filter { $0.b - $0.a <= Entrenos.tope && $0.b - $0.a >= 300 }).map { (e: $0, s: nil as Sesion?) }
        for s in sesiones where s.a >= a && s.a < b {
            if let i = base.firstIndex(where: { min($0.e.b, s.b) - max($0.e.a, s.a) > 0.3 * (s.b - s.a) }) {
                base[i].s = s
                base[i].e.origen = Entrenos.sumar(base[i].e.origen, "Hevy")
            } else {
                base.append((cerrar(Entreno(a: s.a, b: s.b, nombre: s.titulo, fuerza: true, origen: "Hevy")), s))
            }
        }
        var extra = 0.0
        let lista = base.sorted { $0.e.a < $1.e.a }.map { x -> Actividad in
            let z = zonas(x.e.a, x.e.b, maximo), minutos = (x.e.b - x.e.a) / 60
            var c = Motor.carga(z.min)
            let estimado = z.cubierto < 0.4 * minutos
            if estimado {
                let supuesta = min(minutos, 120) * (x.e.fuerza ? 1.5 : 2)
                extra += max(0, supuesta - c)
                c = max(c, supuesta)
            }
            let p = datos.pulso.corte(x.e.a, x.e.b) { $0.t }.map(\.v)
            return Actividad(a: x.e.a, b: x.e.b, nombre: x.s?.titulo ?? x.e.nombre, esfuerzo: Motor.esfuerzo(c),
                             pulso: estimado || p.isEmpty ? nil : Est.media(p), estimado: estimado,
                             fuerza: x.e.fuerza || x.s != nil, tonelaje: x.s?.tonelaje(registro),
                             zonas: estimado ? nil : z.min, km: x.e.km, origen: x.e.origen, abierto: x.e.abierto)
        }
        return (lista, extra)
    }

    /// Esfuerzo y entrenamientos de días antiguos. No toca los puntajes: esos usan solo los días recientes.
    func cargas(_ desde: Dia, _ hasta: Dia, maximo: Double) -> [DiaCarga] {
        var r: [DiaCarga] = [], d = desde
        while d <= hasta {
            let act = actividades(d, maximo), z = zonas(Cal.inicio(d), Cal.inicio(Cal.sumar(d, 1)), maximo)
            if z.cubierto >= 60 || !act.lista.isEmpty {
                r.append(DiaCarga(dia: d, esfuerzo: Motor.esfuerzo(Motor.carga(z.min) + act.extra), actividades: act.lista))
            }
            d = Cal.sumar(d, 1)
        }
        return r
    }

    // MARK: Bases

    struct Base { var media: Double; var desv: Double; var n: Int; var valores: [Double] }

    /// Últimos valores anteriores a `d`: los de 150 días y, si son muy pocos, los más antiguos.
    private func base(_ serie: [(d: Dia, v: Double)], antesDe d: Dia, piso: Double) -> Base? {
        var previos = serie.filter { $0.d < d }
        // Al volver de un receso, el cuerpo en pausa no es la medida de lo normal.
        if registro.receso(d) == nil {
            let activos = previos.filter { registro.receso($0.d) == nil }
            if activos.count >= Motor.diasMinimos { previos = activos }
        }
        let limite = Cal.sumar(d, -150)
        var q = previos.filter { $0.d >= limite }.suffix(45).map(\.v)
        let recientes = q.count
        if q.count < Motor.diasMinimos { q = previos.suffix(45).map(\.v) }
        guard q.count >= Motor.diasMinimos else { return nil }
        return Base(media: Est.media(q), desv: max(piso, Est.desv(q)), n: recientes, valores: q)
    }

    private func metrica(_ v: Double, _ b: Base?, registroLog: Bool = false) -> Metrica {
        guard let b else { return Metrica(valor: v) }
        let x = registroLog ? log(v) : v
        let lo = b.media - b.desv, hi = b.media + b.desv
        return Metrica(valor: v, rango: Rango(bajo: registroLog ? exp(lo) : lo, alto: registroLog ? exp(hi) : hi), z: (x - b.media) / b.desv)
    }

    // MARK: Cálculo

    func calcular() -> Resultado {
        let maximo = pulsoMaximo
        let lista = (0..<historia).reversed().map { Cal.sumar(hoy, -$0) }
        var dias: [Dia: ResumenDia] = [:]

        // 1. Noches y actividad de cada día
        for d in lista {
            var r = ResumenDia(dia: d)
            r.receso = registro.receso(d)?.motivo
            r.noche = DetectorSueno.noche(d, datos, registro, hasta: ahora)
            // La noche no cuenta hasta que lleva un rato despierto.
            if let n = r.noche, d == hoy, n.origen == .detectado, ahora - n.b < 600 { r.noche = nil }
            if d == hoy, r.noche == nil {
                let p = datos.pulso.corte(Cal.inicio(d) - 3 * 3600, ahora) { $0.t }
                r.lecturas = p.count
                r.ultimaLectura = p.last?.t
            }
            let a = Cal.inicio(d), b = min(ahora, Cal.inicio(Cal.sumar(d, 1)))
            let act = actividades(d, maximo)
            r.actividades = act.lista
            let z = zonas(a, b, maximo)
            r.zonas = z.min
            if z.cubierto >= 60 || !act.lista.isEmpty { r.esfuerzo = Motor.esfuerzo(Motor.carga(z.min) + act.extra) }
            r.pasos = datos.pasos.corte(a, b) { $0.a }.reduce(0) { $0 + $1.v }
            r.energia = datos.energia.corte(a, b) { $0.a }.reduce(0) { $0 + $1.v }
            r.minutosFuerza = act.lista.filter(\.fuerza).reduce(0) { $0 + ($1.b - $1.a) / 60 }
            dias[d] = r
        }

        // 2. Series diarias
        let conLatidos = datos.hrv.suffix(400).filter { $0.rmssd != nil }.count
        let usaRMSSD = conLatidos * 2 >= min(400, datos.hrv.count)
        let hrv = datos.hrv.compactMap { l -> Muestra? in
            (usaRMSSD ? l.rmssd : l.sdnn).flatMap { $0 > 5 && $0 < 300 ? Muestra(t: l.t, v: $0) : nil }
        }
        var porDia: [Dia: [Muestra]] = [:]
        for m in hrv { porDia[Cal.dia(m.t), default: []].append(m) }
        var matinal: [(d: Dia, v: Double)] = [], nocturna: [(d: Dia, v: Double)] = [], diaria: [(d: Dia, v: Double)] = []
        var hora: [Dia: Double] = [:], lecturasNoche: [Dia: Int] = [:], respiro: [Dia: Muestra] = [:]
        // Sin tope, para mostrar también la lectura que se descarta.
        let todas = datos.hrv.compactMap { l in (usaRMSSD ? l.rmssd : l.sdnn).map { Muestra(t: l.t, v: $0) } }
        func respirando(_ t: Double) -> Bool { datos.atencion.corte(t - 1800, t + 60) { $0.a }.contains { t <= $0.b + 120 } }
        for d in porDia.keys.sorted() {
            let ini = Cal.inicio(d)
            diaria.append((d, Est.media(porDia[d]!.map { log($0.v) })))
            if let n = dias[d]?.noche {
                let cerca = hrv.corte(n.b - 600, n.b + 3600) { $0.t }
                let r = cerca.filter { respirando($0.t) }
                let m = r.isEmpty ? Array(cerca) : r
                if let u = m.last { matinal.append((d, Est.mediana(m.map { log($0.v) }))); hora[d] = u.t }
                respiro[d] = m.last ?? todas.corte(n.b - 600, n.b + 3600) { $0.t }.last
                // Con varias lecturas dormido, la mediana no se mueve por una mal tomada.
                var q = hrv.corte(n.a, n.b - 600) { $0.t }
                lecturasNoche[d] = q.count
                if q.count < 3 { q = hrv.corte(n.a, n.b + 3600) { $0.t } }
                if !q.isEmpty { nocturna.append((d, Est.mediana(q.map { log($0.v) }))) }
            } else {
                // Varias lecturas de madrugada: tenía puesto el reloj. Una suelta puede ser de cualquier cosa.
                let q = hrv.corte(ini + 3600, ini + 10 * 3600) { $0.t }
                lecturasNoche[d] = q.count
                if q.count >= 3 { nocturna.append((d, Est.mediana(q.map { log($0.v) }))) }
                // Sin noche, solo una sesión de Respirar dice que la lectura es de recién despierto.
                // Tomar la primera de la mañana mezclaba los días en que se puso el reloj para el gimnasio.
                if let m = hrv.corte(ini + 5 * 3600, ini + 13 * 3600, { $0.t }).filter({ respirando($0.t) }).first {
                    matinal.append((d, log(m.v)))
                    hora[d] = m.t
                    respiro[d] = m
                }
            }
        }
        let mDia = Dictionary(uniqueKeysWithValues: matinal.map { ($0.d, $0.v) })
        let nDia = Dictionary(uniqueKeysWithValues: nocturna.map { ($0.d, $0.v) })
        let dDia = Dictionary(uniqueKeysWithValues: diaria.map { ($0.d, $0.v) })

        let (subida, aciertos) = Inquietud.ajustar(registro, datos.pulso)
        var reposoSalud: [Dia: Double] = [:]
        for m in datos.reposo { reposoSalud[Cal.dia(m.t)] = m.v }
        let serieSalud = reposoSalud.keys.sorted().map { (d: $0, v: reposoSalud[$0]!) }
        var serieNoche: [(d: Dia, v: Double)] = [], pulsoNoche: [(d: Dia, v: Double)] = [], serieResp: [(d: Dia, v: Double)] = []
        for d in lista {
            guard let n = dias[d]!.noche else { continue }
            dias[d]!.noche!.inquietos = Inquietud.ratos(n, pulso: datos.pulso, pasos: datos.pasos, subida: subida)
            if let q = registro.despertares?[d] { Inquietud.aplicar(q, a: &dias[d]!.noche!) }
            let q = datos.pulso.corte(n.a, n.b) { $0.t }
            if q.count >= 20 {
                dias[d]!.noche!.pulsoMedio = Est.media(q.map(\.v))
                pulsoNoche.append((d, Est.media(q.map(\.v))))
                if let r = Motor.minimoSostenido(Array(q)) { serieNoche.append((d, r)) }
            }
            let resp = datos.respiracion.corte(n.a, n.b) { $0.t }.map(\.v)
            if resp.count >= 3 { serieResp.append((d, Est.mediana(resp))) }
        }
        let nocheReposo = Dictionary(uniqueKeysWithValues: serieNoche.map { ($0.d, $0.v) })
        let respDia = Dictionary(uniqueKeysWithValues: serieResp.map { ($0.d, $0.v) })

        // 3. Puntajes, en orden: cada día usa los anteriores
        for (i, d) in lista.enumerated() {
            var r = dias[d]!
            let ayer = i > 0 ? dias[lista[i - 1]] : nil
            let extra = min(45, max(0, (ayer?.esfuerzo ?? 0) - 10) * 5)
            let siesta = Double(registro.siestas[d] ?? 0)

            if var n = r.noche {
                n.necesidad = max(300, Motor.necesidadBase + extra + min(45, 0.15 * (ayer?.deuda ?? 0)) - siesta)
                let ult = lista[max(0, i - 6)...i].compactMap { x -> (Double, Double)? in
                    guard let m = x == d ? n : dias[x]!.noche else { return nil }
                    return (Cal.minutosNoche(m.a, x), Cal.minutosNoche(m.b, x))
                }
                if ult.count >= 3 {
                    let v = (Est.desv(ult.map(\.0)) + Est.desv(ult.map(\.1))) / 2
                    n.variacion = v
                    n.regularidad = (1 - 0.18 * v / 60).entre(0, 1)
                }
                let partes = [(0.5, n.suficiencia), (0.3, n.regularidad), (0.2, n.eficiencia)]
                let hay = partes.compactMap { p in p.1.map { (p.0, $0) } }
                n.puntaje = 100 * hay.reduce(0) { $0 + $1.0 * $1.1 } / hay.reduce(0) { $0 + $1.0 }
                if let p = n.pulsoMedio, let b = base(pulsoNoche, antesDe: d, piso: 2.5) {
                    n.estres = 3 * Est.normal(0.8 * (p - b.media) / b.desv - 1.1)
                }
                // Entre 7 y 8 horas no suma ni resta. Sobre la meta se paga lo que se debía.
                let durmio = n.minutos + siesta, falta = durmio - Motor.sinDeuda - extra, sobra = durmio - Motor.necesidadBase - extra
                r.saldo = falta < 0 ? falta : max(0, sobra)
                r.noche = n
            }
            dias[d] = r
            let saldos = lista[max(0, i - 13)...i].compactMap { dias[$0]!.saldo }
            r.nochesDeuda = saldos.count
            // En orden: dormir de más paga la deuda, pero no se guarda para después.
            r.deuda = saldos.isEmpty ? nil : saldos.reduce(0) { max(0, $0 - $1) }

            // HRV: la de la mañana y, si no hay, el promedio de tres días.
            var partes: [(peso: Double, z: Double)] = []
            var dias0 = 0
            // Respirar sube la HRV: mientras no haya mañanas con qué comparar, o si el valor se dispara, vale más la noche.
            let buenaNoche = (lecturasNoche[d] ?? 0) >= 3
            let pocas = (base(matinal, antesDe: d, piso: 0.12)?.n ?? 0) < Motor.mananasMinimas
            let salta = abs((mDia[d] ?? 0) - (nDia[d] ?? 0)) > log(2.2)
            if buenaNoche, pocas || salta || mDia[d] == nil, let x = respiro[d] {
                r.respiro = x.v
                r.horaRespiro = x.t
                r.mananas = salta && !pocas || mDia[d] == nil ? nil : matinal.filter { $0.d <= d && $0.d >= Cal.sumar(d, -150) }.count
            }
            // Con menos de 5 días parecidos se compara con el resto de las lecturas, que son de día y suelen ser más bajas:
            // sirve para orientar el puntaje, pero no se muestra como rango habitual.
            func hrvDe(_ v: Double, _ peso: Double, _ serie: [(d: Dia, v: Double)]) {
                dias0 = serie.filter { $0.d < d && $0.d >= Cal.sumar(d, -150) }.count
                if let b = base(serie, antesDe: d, piso: 0.12) {
                    r.hrv = metrica(v, b, registroLog: true)
                    partes.append((peso, r.hrv!.z!))
                } else {
                    r.hrv = metrica(v, nil)
                    if let b = base(diaria, antesDe: d, piso: 0.12) { partes.append((peso, metrica(v, b, registroLog: true).z!.entre(-1, 1))) }
                }
            }
            if let v = mDia[d], !(buenaNoche && (pocas || salta)) {
                hrvDe(exp(v), 0.5, pocas ? nocturna : matinal)
                r.hrvMatinal = true
                r.horaHRV = hora[d]
            } else {
                var q = (0...2).compactMap { nDia[Cal.sumar(d, -$0)] }
                if q.isEmpty { q = (0...2).compactMap { dDia[Cal.sumar(d, -$0)] } }
                if !q.isEmpty {
                    hrvDe(exp(buenaNoche ? nDia[d]! : Est.media(q)), 0.4, nocturna)
                    r.hrvNoche = buenaNoche
                }
            }
            // El de la noche manda. El de Salud se mide despierto, llega en la tarde y es más alto:
            // mezclarlos cambiaría el puntaje a mitad del día.
            if let v = nocheReposo[d] {
                let b = base(serieNoche, antesDe: d, piso: 2)
                r.reposo = metrica(v, (b?.n ?? 0) >= Motor.diasMinimos ? b : nil)
            } else if let v = reposoSalud[d] {
                r.reposo = metrica(v, base(serieSalud, antesDe: d, piso: 2))
            }
            if let n = r.noche {
                func signo(_ t: Signo.Tipo, _ v: Double?, _ serie: [(d: Dia, v: Double)], _ piso: Double, log l: Bool = false) -> Signo? {
                    guard let v else { return nil }
                    let previas = serie.filter { $0.d < d && $0.d >= Cal.sumar(d, -150) }.count
                    var s = Signo(tipo: t, valor: l ? exp(v) : v, noches: previas)
                    if let b = base(serie, antesDe: d, piso: piso), previas >= Motor.diasMinimos {
                        let lo = b.media - Signo.ancho * b.desv, hi = b.media + Signo.ancho * b.desv
                        s.rango = Rango(bajo: l ? exp(lo) : lo, alto: l ? exp(hi) : hi)
                        s.z = (v - b.media) / b.desv
                    }
                    return s
                }
                let horas = lista.compactMap { x in dias[x]!.noche.map { (d: x, v: $0.minutos / 60) } }
                r.signos = [signo(.pulso, nocheReposo[d], serieNoche, 2), signo(.hrv, (lecturasNoche[d] ?? 0) >= 3 ? nDia[d] : nil, nocturna, 0.12, log: true),
                            signo(.respiracion, respDia[d], serieResp, 0.5), signo(.horas, n.minutos / 60, horas, 0.5)].compactMap { $0 }
            }
            let resto = partes.first?.peso == 0.4 ? 0.3 : 0.25
            if let z = r.reposo?.z { partes.append((resto, -z)) }
            let hayCuerpo = !partes.isEmpty
            if let n = r.noche { partes.append((resto, (n.puntaje - 75) / 16)) }
            if let v = respDia[d] { r.respiracion = metrica(v, base(serieResp, antesDe: d, piso: 0.4)) }
            r.diasBase = min(Motor.diasCalibrar, dias0 + (r.hrvMatinal || buenaNoche ? 1 : 0))
            r.calibrando = dias0 < Motor.diasCalibrar

            // Sin noche ni lectura de la mañana no hay con qué decir cómo amaneció.
            let peso = partes.reduce(0) { $0 + $1.peso }
            if r.noche != nil || r.hrvMatinal || buenaNoche, hayCuerpo {
                // Mientras calibra es prudente: con pocos días parecidos el puntaje se queda más cerca del centro.
                let confianza = 0.3 + 0.7 * min(1, Double(dias0) / Double(Motor.diasCalibrar))
                let z = confianza * partes.reduce(0) { $0 + $1.peso * $1.z.entre(-2.5, 2.5) } / peso
                let rec = (100 * Est.normal((z * 1.3).entre(-1.8, 1.8) + 0.25)).entre(1, 99)
                r.recuperacion = rec
                let c = 4 + 0.11 * rec
                if r.receso == nil { r.meta = Rango(bajo: (c - 1.5).rounded(), alto: (c + 1.5).rounded()) }
            }
            dias[d] = r
        }

        estres(lista, &dias, diaria)

        // 4. Resumen general
        var res = Resultado(calculado: ahora, pulsoMaximo: maximo)
        res.subida = subida
        res.aciertos = aciertos
        let rec = lista.suffix(60).compactMap { dias[$0]!.recuperacion }.suffix(30)
        if rec.count >= 7 { res.rangoRecuperacion = Rango(bajo: Est.percentil(Array(rec), 0.15), alto: Est.percentil(Array(rec), 0.85)) }
        let h = dias[hoy]!
        let extraHoy = min(45, max(0, (h.esfuerzo ?? 0) - 10) * 5)
        res.necesidadHoy = Motor.necesidadBase + extraHoy + min(45, 0.15 * (h.deuda ?? 0))
        let despertares = lista.suffix(21).compactMap { x in dias[x]!.noche.map { Cal.minutosNoche($0.b, x) } }
        if despertares.count >= 3 {
            let m = Est.mediana(despertares)
            res.habitualDespertar = m
            res.dormirCerca = m - res.necesidadHoy - 15
        }
        let v = datos.vo2.filter { $0.t > ahora - 365 * 86400 }
        if let u = v.last {
            res.vo2 = u.v
            let antes = v.filter { $0.t < u.t - 60 * 86400 && $0.t > u.t - 150 * 86400 }
            if !antes.isEmpty { res.vo2Cambio = u.v - Est.media(antes.map(\.v)) }
        }
        res.edad = edad(lista.map { dias[$0]! })
        res.dias = lista.suffix(120).map { x in
            var r = dias[x]!
            if x < Cal.sumar(hoy, -1) { r.estres = [] }
            return r
        }
        return res
    }

    /// Días anteriores a `dia`, de a 120. Cada pasada calcula como si fuera ese momento, igual que se habría visto entonces.
    static func pasados(_ datos: Datos, _ registro: Registro, _ sesiones: [Sesion], antesDe dia: Dia, pasadas: Int) -> [ResumenDia] {
        var r: [ResumenDia] = [], corte = dia
        for _ in 0..<pasadas {
            var q = Motor(datos: datos, registro: registro, sesiones: sesiones, ahora: Cal.inicio(corte) - 1).calcular().dias
            for i in q.indices { q[i].estres = [] }
            r = q + r
            corte = q.first?.dia ?? corte
        }
        return r
    }

    /// Menor promedio de 30 minutos seguidos.
    static func minimoSostenido(_ q: [Muestra]) -> Double? {
        var mejor: Double?, i = 0
        for j in q.indices {
            while q[j].t - q[i].t > 1800 { i += 1 }
            if j - i >= 4 {
                let m = Est.media(q[i...j].map(\.v))
                mejor = min(mejor ?? m, m)
            }
        }
        return mejor
    }

    // MARK: Estrés

    private func estres(_ lista: [Dia], _ dias: inout [Dia: ResumenDia], _ diaria: [(d: Dia, v: Double)]) {
        let paso = 900.0
        let usar = lista
        var pulso: [Dia: [Double?]] = [:]
        for d in usar {
            let t0 = Cal.inicio(d), fin = min(ahora, Cal.inicio(Cal.sumar(d, 1)))
            let n = max(0, Int(((fin - t0) / paso).rounded(.up)))
            var suma = [Double](repeating: 0, count: n), cuenta = suma, pasos = suma
            for m in datos.pulso.corte(t0, fin, { $0.t }) { let i = Int((m.t - t0) / paso); suma[i] += m.v; cuenta[i] += 1 }
            for p in datos.pasos.corte(t0 - 1800, fin, { $0.a }) where p.b >= t0 {
                let i = max(0, Int((p.a - t0) / paso)), j = min(n - 1, Int((p.b - t0) / paso))
                guard i <= j else { continue }
                for k in i...j { pasos[k] += p.v / Double(j - i + 1) }
            }
            let r = dias[d]!
            let siguiente = dias[Cal.sumar(d, 1)]?.noche
            var puntos: [PuntoEstres] = [], x = [Double?](repeating: nil, count: n)
            for i in 0..<n {
                let t = t0 + (Double(i) + 0.5) * paso
                let duerme = [r.noche, siguiente].compactMap { $0 }.contains { t >= $0.a && t <= $0.b }
                // Después de entrenar el pulso sigue alto un rato: tampoco es estrés.
                let entrena = r.actividades.contains { t >= $0.a - paso && t <= $0.b + 1800 }
                let tipo: PuntoEstres.Tipo = duerme ? .durmiendo : entrena || pasos[i] > 60 || (i > 0 && pasos[i - 1] > 150) ? .movimiento : cuenta[i] == 0 ? .sinReloj : .quieto
                if tipo == .quieto { x[i] = suma[i] / cuenta[i] }
                puntos.append(PuntoEstres(t: t0 + Double(i) * paso, tipo: tipo))
            }
            pulso[d] = x
            dias[d]!.estres = puntos
        }
        for d in usar.suffix(120) {
            var q: [Double] = [], n = 0
            let quincena = Cal.sumar(d, -14), limite = Cal.sumar(d, -61)
            for x in usar.reversed() where x < d {
                let v = pulso[x]!.compactMap { $0 }
                guard v.count >= 6 else { continue }
                if (x < quincena && n >= 3) || x < limite { break }
                q += v; n += 1
            }
            guard n >= 3 else { continue }
            dias[d]!.estresBase = true
            dias[d]!.estresDias = n
            let m = Est.mediana(q)
            let s = max(5, 1.4826 * Est.mediana(q.map { abs($0 - m) }))
            let bh = base(diaria, antesDe: d, piso: 0.15)
            for i in dias[d]!.estres.indices {
                guard let v = pulso[d]![i] else { continue }
                let t = dias[d]!.estres[i].t
                var z = (v - m) / s
                let h = datos.hrv.corte(t - 1800, t + 2700) { $0.t }.compactMap { $0.rmssd ?? $0.sdnn }
                if let bh, !h.isEmpty { z -= 0.35 * ((log(Est.media(h)) - bh.media) / bh.desv).entre(-2, 2) }
                dias[d]!.estres[i].valor = 3 * Est.normal(0.75 * z - 0.45)
            }
            let v = dias[d]!.estres.compactMap(\.valor)
            guard !v.isEmpty else { continue }
            dias[d]!.estresMedio = Est.media(v)
            dias[d]!.estresMinutos = [v.filter { $0 < 1 }, v.filter { $0 >= 1 && $0 < 2 }, v.filter { $0 >= 2 }].map { Double($0.count) * paso / 60 }
            let ini = Cal.inicio(d)
            dias[d]!.estresHoras = (0..<24).map { h in
                let z = dias[d]!.estres.filter { Int(($0.t - ini) / 3600) == h }.compactMap(\.valor)
                return z.isEmpty ? nil : Est.media(z)
            }
        }
    }

    // MARK: Edad corporal

    private func edad(_ dias: [ResumenDia]) -> EdadCorporal? {
        guard let real = edadReal else { return nil }
        let largo = factores(dias), corto = factores(Array(dias.suffix(30)))
        guard largo.lista.count >= 4 else { return nil }
        let suma = largo.lista.reduce(0) { $0 + $1.anos }
        // El ritmo compara los mismos factores en ambos períodos.
        var ritmo: Double?
        let comunes = corto.lista.compactMap { c in largo.lista.first { $0.nombre == c.nombre }.map { (c.anos, $0.anos) } }
        if comunes.count >= 4 {
            ritmo = (1 + 0.4 * comunes.reduce(0) { $0 + $1.0 - $1.1 }).entre(0.5, 1.5)
        }
        return EdadCorporal(real: real, estimada: real + suma, ritmo: ritmo,
                            factores: largo.lista.sorted { $0.anos < $1.anos }, faltan: largo.faltan)
    }

    private func factores(_ dias: [ResumenDia]) -> (lista: [Factor], faltan: [String]) {
        var r: [Factor] = [], faltan: [String] = []
        func poner(_ nombre: String, _ v: Double?, _ detalle: (Double) -> String, _ anos: (Double) -> Double) {
            if let v { r.append(Factor(nombre: nombre, detalle: detalle(v), anos: anos(v))) } else { faltan.append(nombre) }
        }
        let t0 = Cal.inicio(dias.first!.dia), semanas = Double(dias.count) / 7
        let noches = dias.compactMap(\.noche)
        let conPulso = dias.filter { $0.esfuerzo != nil }.count
        let zonas = dias.reduce([0.0, 0, 0, 0, 0]) { zip($0, $1.zonas).map(+) }.map { $0 / semanas }
        let edad = edadReal ?? 30
        let sano = 46 - 0.25 * max(0, edad - 25)

        poner("VO₂ máx.", datos.vo2.last { $0.t > ahora - 365 * 86400 }?.v, { F.n($0, 0) }) { (-0.2 * ($0 - sano)).entre(-2.5, 2.5) }
        let fuerza = dias.reduce(0) { $0 + $1.minutosFuerza } / semanas
        poner("Fuerza", fuerza, { F.duracion($0) + " por semana" }) { (-0.25 * ($0 - 60) / 60).entre(-0.8, 0.4) }
        let reposo = datos.reposo.filter { $0.t >= t0 }.map(\.v)
        poner("Pulso en reposo", reposo.count >= 3 ? Est.media(reposo) : nil, { F.n($0, 0) + " lpm" }) { (0.07 * ($0 - 62)).entre(-1.2, 1.5) }
        if let m = datos.masaMagra.last, let h = datos.altura, h > 1 {
            poner("Masa magra", m.v, { F.n($0, 0) + " kg" }) { (-0.2 * ($0 / (h * h) - 19)).entre(-0.6, 0.8) }
        } else { faltan.append("Masa magra") }
        let suficiente = conPulso >= 5
        poner("Zonas 1 a 3", suficiente ? zonas[0] + zonas[1] + zonas[2] : nil, { F.duracion($0) + " por semana" }) { (-0.2 * ($0 - 150) / 100).entre(-0.8, 0.4) }
        poner("Zonas 4 y 5", suficiente ? zonas[3] + zonas[4] : nil, { F.duracion($0) + " por semana" }) { (-0.01 * ($0 - 20)).entre(-0.5, 0.2) }
        let pasos = dias.map(\.pasos).filter { $0 > 200 }
        poner("Pasos", pasos.count >= 7 ? Est.media(pasos) : nil, { F.miles($0) + " al día" }) { (-0.1 * ($0 - 7500) / 1000).entre(-0.6, 0.7) }
        poner("Horas de sueño", noches.count >= 5 ? Est.media(noches.map(\.minutos)) : nil, { F.duracion($0) }) { (0.5 * (7.25 - $0 / 60)).entre(-0.2, 1.2) }
        let reg = noches.compactMap(\.regularidad)
        poner("Regularidad", reg.count >= 5 ? Est.media(reg) * 100 : nil, { F.n($0, 0) + " %" }) { (0.04 * (80 - $0)).entre(-0.4, 1.2) }
        return (r, faltan)
    }
}
