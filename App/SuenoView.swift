import SwiftUI

struct SuenoView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("vistaSueno") private var vista = Parte.sueno.inicial
    /// Una noche anterior, abierta desde la lista. Vacío muestra la de hoy.
    var pasada: Dia?
    @State private var periodo = SelectorPeriodo.inicial
    @State private var abierto = false
    @State private var sel: Double? = ProcessInfo.processInfo.arguments.contains("-recorrer") ? Cal.inicio(20261224) + 12720 : nil

    init(pasada: Dia? = nil) { self.pasada = pasada }

    var body: some View {
        Pantalla(t: "Sueño") {
            if let pasada {
                Text(nombre(pasada)).font(.subheadline).foregroundColor(.sub)
                if let d = e.dias.first(where: { $0.dia == pasada }), let n = d.noche { resumen(n, d); noche(n, d); signos(d); detalle(n) }
            } else {
                SelectorPeriodo(periodo: $periodo)
                if periodo == .dia { hoy } else { PeriodoSueno(p: periodo).id(periodo) }
            }
        }
    }

    private func nombre(_ d: Dia) -> String { "Noche del \(Cal.sumar(d, -1) % 100) al \(d % 100) de \(F.meses[d / 100 % 100 - 1])" }

    @ViewBuilder private var hoy: some View {
        Text(nombre(e.hoy)).font(.subheadline).foregroundColor(.sub)
        if let r = e.resultado, let d = e.dia {
            if let n = d.noche { resumen(n, d); noche(n, d); signos(d); detalle(n) } else { sinNoche(d) }
            deuda(d, r)
            Titulo("Últimas 7 noches")
            Noches7(dias: Array(r.dias.suffix(7))).frame(height: 194).tarjeta()
            if let h = r.dormirCerca, let w = r.habitualDespertar {
                VStack(alignment: .leading, spacing: 5) {
                    Cabecera(icono: "moon.fill", t: "Esta noche", c: .sue, flecha: false)
                    Text("Duérmete cerca de las \(F.horaNoche(h))").font(.title3.bold())
                    Text("Necesitas \(F.duracion(r.necesidadHoy)) y sueles despertar a las \(F.horaNoche(w)).").font(.subheadline).foregroundColor(.sub)
                }
                .tarjeta()
            }
        }
    }

    private func resumen(_ n: Noche, _ d: ResumenDia) -> some View {
        let despierto = n.despierto.reduce(0) { $0 + $1.b - $1.a } / 60, q = n.inquietos?.count ?? 0
        func signo(_ t: Signo.Tipo) -> Signo? { d.signos?.first { $0.tipo == t } }
        let media = e.resultado?.media { $0.noche?.puntaje }
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                if vista == .circulo {
                    Aro(n.puntaje / 100, lado: 118, marca: media.map { $0 / 100 }, color: { _ in .sue }) { Centro(F.n(n.puntaje), "", "de 100", t: 36) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(Textos.titularSueno(n)).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                    if vista != .circulo {
                        HStack(alignment: .lastTextBaseline, spacing: 8) {
                            Tiempo(m: n.minutos, t: 46)
                            Text("de \(F.duracion(n.necesidad))").font(.system(.title3, design: .rounded).weight(.semibold)).foregroundColor(.sub).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    Text(Textos.resumenSueno(n)).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if vista == .circulo, let media { Leyenda("Tu promedio de 30 días: \(F.n(media)) de 100", .coach) }
            Raya()
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .topLeading), count: 3), alignment: .leading, spacing: 16) {
                dato("Despertares", "\(n.despierto.count)", "", despierto >= 1 ? "\(F.duracion(despierto)) en total" : q > 0 ? "\(q) \(q == 1 ? "rato inquieto" : "ratos inquietos")" : "ninguno marcado")
                dato("Regularidad", n.regularidad.map { F.n($0 * 100) } ?? "--", n.regularidad == nil ? "" : "%", n.regularidad == nil ? "con 3 noches" : "de tus horarios")
                dato("Pulso", signo(.pulso), "lpm", 0, n.pulsoMedio)
                dato("Variabilidad", signo(.hrv), "ms", 0, nil)
                dato("Respiración", signo(.respiracion), "rpm", 1, nil)
                dato("Eficiencia", F.n(n.eficiencia * 100), "%", "del tiempo en cama")
            }
        }
        .tarjeta()
    }

    private func dato(_ n: String, _ s: Signo?, _ u: String, _ dec: Int, _ otro: Double?) -> some View {
        let v = s?.valor ?? otro
        return dato(n, v.map { F.n($0, dec) } ?? "--", v == nil ? "" : u, s.map(Textos.breve) ?? (v == nil ? "sin lecturas" : "calibrando"), s?.cansancio == true ? .esf : .sue)
    }

    private func dato(_ n: String, _ v: String, _ u: String, _ d: String, _ c: Color = .sue) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(n).font(.footnote).foregroundColor(.sub).lineLimit(1).minimumScaleFactor(0.8)
            Numero(v, u, 22)
            Text(d).font(.caption).foregroundColor(c).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func noche(_ n: Noche, _ d: ResumenDia) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            BarraSueno(n: n, alto: 34, meta: "Necesitabas ")
            Text(Textos.puntajeSueno(n)).nota()
            Raya()
            HStack {
                Text("Tu noche, hora a hora").font(.callout.weight(.semibold))
                Spacer()
                if !(n.inquietos ?? []).isEmpty { leyenda("Inquieto", .inquieto) }
                if !n.despierto.isEmpty { leyenda("Despierto", .mal) }
            }
            RecorrerNoche(n: n, dia: d.dia, sel: $sel)
            HStack {
                Text(F.hora(n.a))
                Spacer()
                Text(n.origen == .corregido ? "Corregido por ti" : n.origen == .salud ? "Registrado por el Watch" : "Detectado por pulso y movimiento").font(.footnote).foregroundColor(.sub)
                Spacer()
                Text(F.hora(n.b))
            }
            .font(.subheadline.weight(.semibold))
            if let t = Textos.inquietos(n) { Text(t).nota().fixedSize(horizontal: false, vertical: true) }
            RespuestasNoche(n: n, dia: d.dia, sel: $sel)
            // Las de hace más de cuatro meses no se vuelven a calcular al tocar algo.
            if d.dia >= e.resultado?.dias.first?.dia ?? 0 {
                Button(abierto ? "Listo" : "Corregir horario") { withAnimation { abierto.toggle() } }.buttonStyle(BotonAncho(c: .sue, lleno: false))
                if abierto { corregir(n, d) }
            }
        }
        .tarjeta()
    }

    private func corregir(_ n: Noche, _ d: ResumenDia) -> some View {
        VStack(spacing: 10) {
            paso("Me dormí", F.hora(n.a)) { cambiar(d.dia, Horario(a: n.a + $0 * 900, b: n.b)) }
            paso("Desperté", F.hora(n.b)) { cambiar(d.dia, Horario(a: n.a, b: n.b + $0 * 900)) }
            paso("Siesta", F.duracion(Double(e.registro.siestas[d.dia] ?? 0))) {
                e.registro.siestas[d.dia] = max(0, (e.registro.siestas[d.dia] ?? 0) + Int($0) * 15)
                e.recalcular()
            }
            if n.origen == .corregido {
                Button("Volver a lo detectado") { e.registro.horarios[d.dia] = nil; e.recalcular() }.font(.subheadline).foregroundColor(.sue).frame(minHeight: 44)
            }
        }
    }

    private func paso(_ t: String, _ v: String, _ f: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(t).font(.callout)
            Spacer()
            ForEach([-1.0, 1.0], id: \.self) { s in
                if s > 0 { Text(v).font(.system(.body, design: .rounded).weight(.semibold)).frame(minWidth: 62).monospacedDigit() }
                Button(s < 0 ? "−15" : "+15") { f(s) }
                    .font(.subheadline.weight(.semibold)).foregroundColor(.primary).frame(width: 52, height: 44).background(Color.pista, in: Capsule())
                    .accessibilityLabel("\(t), 15 minutos \(s < 0 ? "menos" : "más")")
            }
        }
    }

    private func cambiar(_ d: Dia, _ h: Horario) {
        guard h.b - h.a >= 3600, h.b - h.a <= 16 * 3600 else { return }
        e.registro.horarios[d] = h
        e.recalcular()
    }

    private func sinNoche(_ d: ResumenDia) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Vacio(icono: "moon.zzz", t: "No hay sueño registrado", d: Textos.sinNoche(d) + " También puedes anotar el horario a mano.", c: .sue)
            Button("Anotar la noche a mano") {
                let t = Cal.inicio(d.dia)
                cambiar(d.dia, Horario(a: t + 2 * 3600, b: t + 10 * 3600))
                abierto = true
            }
            .buttonStyle(BotonAncho(c: .sue))
        }
    }

    private func leyenda(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 11, height: 11); Text(t).nota() }
    }

    @ViewBuilder private func signos(_ d: ResumenDia) -> some View {
        if let q = d.signos, !q.isEmpty {
            TituloInfo("Signos de la noche", .signos)
            VStack(alignment: .leading, spacing: 0) {
                if let t = Textos.signos(d) {
                    Text(t).font(.callout.weight(d.signosAlerta ? .semibold : .regular)).fixedSize(horizontal: false, vertical: true).padding(.vertical, 14)
                    Raya()
                }
                ForEach(q) { s in
                    let x = Textos.nombre(s.tipo), c: Color = s.cansancio ? .esf : .sue
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(x.0).font(.callout.weight(.semibold))
                            Text(Textos.estado(s)).nota()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if let z = s.z { Escala(z: z, c: c).frame(width: 74, height: 22) }
                        Numero(F.n(s.valor, s.tipo == .respiracion || s.tipo == .horas ? 1 : 0), x.1, 22).frame(minWidth: 84, alignment: .trailing)
                    }
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                    if s.tipo != q.last?.tipo { Raya() }
                }
            }
            .lista()
            Text("Se compara contigo, no con otras personas. No es un examen médico.").nota().padding(.horizontal, 6)
        }
    }

    /// Dónde cayó el valor; el tramo de color es el rango propio.
    private struct Escala: View {
        let z: Double, c: Color
        var body: some View {
            Canvas { g, s in
                func x(_ z: Double) -> CGFloat { CGFloat((z.entre(-2.8, 2.8) + 3.5) / 7) * s.width }
                let m = s.height / 2
                g.fill(Path(roundedRect: CGRect(x: 0, y: m - 3, width: s.width, height: 6), cornerRadius: 3), with: .color(.pista))
                g.fill(Path(roundedRect: CGRect(x: x(-Signo.ancho), y: m - 3, width: x(Signo.ancho) - x(-Signo.ancho), height: 6), cornerRadius: 3), with: .color(.sue.opacity(0.4)))
                g.fill(Path(ellipseIn: CGRect(x: x(z) - 6.5, y: m - 6.5, width: 13, height: 13)), with: .color(c))
            }
            .accessibilityHidden(true)
        }
    }

    private func detalle(_ n: Noche) -> some View {
        Group {
            TituloInfo("Detalle", .sueno)
            VStack(spacing: 0) {
                factor("Horas contra necesidad", "\(F.n(n.suficiencia * 100)) %", n.suficiencia, "Necesitabas \(F.duracion(n.necesidad))")
                if let x = n.regularidad { factor("Regularidad", "\(F.n(x * 100)) %", x, "Tus horarios variaron \(F.duracion(n.variacion ?? 0)) esta semana") }
                else { factor("Regularidad", "--", 0, "Aparece con 3 noches en la semana") }
                factor("Eficiencia", "\(F.n(n.eficiencia * 100)) %", n.eficiencia, "Aproximada: el reloj no siempre nota los ratos despierto", ultima: n.estres == nil && n.pulsoMedio == nil)
                if let x = n.estres { factor("Estrés nocturno", F.n(x, 1), x / 3, "\(Textos.nivel(estres: x)). Pulso medio de \(F.n(n.pulsoMedio ?? 0)) lpm mientras dormías", c: .ten, ultima: true) }
                else if let p = n.pulsoMedio { factor("Estrés nocturno", "--", 0, "Calibrando. Pulso medio de \(F.n(p)) lpm mientras dormías", c: .ten, ultima: true) }
            }
            .lista()
        }
    }

    private func factor(_ n: String, _ v: String, _ f: Double, _ d: String, c: Color = .sue, ultima: Bool = false) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack { Text(n).font(.callout.weight(.semibold)); Spacer(); Numero(v, "", 21) }
                Barra(f: f, c: c)
                Text(d).nota()
            }
            .padding(.vertical, 14)
            if !ultima { Raya() }
        }
        .accessibilityElement(children: .combine)
    }

    private func deuda(_ d: ResumenDia, _ r: Resultado) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 0) { Text("Deuda de sueño").font(.callout.weight(.semibold)); Info(.deuda) }.frame(height: 28)
                    if let x = d.deuda { Tiempo(m: x) } else { Numero("--", "", 32, .sub) }
                }
                Spacer()
                Canvas { g, s in
                    let q = r.dias.suffix(14).map(\.saldo), w = s.width / 14
                    for (i, x) in q.enumerated() {
                        guard let x else { g.fill(Path(ellipseIn: CGRect(x: CGFloat(i) * w + 1.5, y: s.height / 2 - 1.5, width: 3, height: 3)), with: .color(.pista)); continue }
                        let h = CGFloat(min(180, abs(x)) / 180) * s.height / 2
                        g.fill(Path(roundedRect: CGRect(x: CGFloat(i) * w, y: x < 0 ? s.height / 2 - h : s.height / 2, width: w * 0.62, height: max(2, h)), cornerRadius: 2), with: .color(x < 0 ? .mal : .sue))
                    }
                }
                .frame(width: 128, height: 40).accessibilityHidden(true)
            }
            Text(d.nochesDeuda == 0 ? "Aparece cuando hay noches registradas." : "Acumulada en \(d.nochesDeuda == 14 ? "14 noches" : "\(d.nochesDeuda) \(d.nochesDeuda == 1 ? "noche registrada" : "noches registradas") de las últimas 14"). Suma lo que duermes bajo 7 h y baja cuando pasas las 8 h.").nota()
        }
        .tarjeta()
    }
}

struct Noches7: View {
    var dias: [ResumenDia]
    var body: some View {
        let q = dias.map { d in d.noche.map { (Cal.minutosNoche($0.a, d.dia) / 60, Cal.minutosNoche($0.b, d.dia) / 60) } }
        let lo = min(4, floor((q.compactMap { $0?.0 }.min() ?? 6) / 2) * 2), hi = max(18, ceil((q.compactMap { $0?.1 }.max() ?? 16) / 2) * 2)
        Canvas { g, s in
            let base = s.height - 20, w = (s.width - 46) / 7
            func y(_ h: Double) -> CGFloat { 6 + CGFloat((h - lo) / (hi - lo)) * (base - 12) }
            for h in stride(from: (lo / 4).rounded(.up) * 4 + 2, through: hi, by: 4) {
                var p = Path(); p.move(to: CGPoint(x: 0, y: y(h))); p.addLine(to: CGPoint(x: s.width - 44, y: y(h)))
                g.stroke(p, with: .color(.linea), lineWidth: 1)
                g.draw(Text(F.horaNoche(h * 60)).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width - 18, y: y(h)))
            }
            for i in q.indices {
                let cx = (CGFloat(i) + 0.5) * w
                if let (a, b) = q[i] { g.fill(Path(roundedRect: CGRect(x: cx - 8, y: y(a), width: 16, height: y(b) - y(a)), cornerRadius: 8), with: .color(.sue.opacity(i == q.count - 1 ? 1 : 0.42))) }
                g.draw(Text(F.letra(dias[i].dia)).font(.caption).foregroundColor(.sub), at: CGPoint(x: cx, y: s.height - 6))
            }
        }
        .accessibilityLabel("Horario de las últimas 7 noches")
        .accessibilityValue(dias.compactMap { d in d.noche.map { "\(F.corto(d.dia)): \(F.hora($0.a)) a \(F.hora($0.b))" } }.joined(separator: ", "))
    }
}
