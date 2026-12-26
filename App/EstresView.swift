import SwiftUI

struct EstresView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("vistaEstres") private var vista = Parte.estres.inicial
    @State private var periodo = SelectorPeriodo.inicial

    var body: some View {
        Pantalla(t: "Estrés") {
            SelectorPeriodo(periodo: $periodo)
            if periodo == .dia { hoy } else { PeriodoEstres(p: periodo).id(periodo) }
        }
    }

    @ViewBuilder private var hoy: some View {
        Text(e.dia?.ultimoEstres.map { "Hoy, última lectura \(F.hora($0.t))" } ?? "Hoy").font(.subheadline).foregroundColor(.sub)
        if let d = e.dia {
            VStack(alignment: .leading, spacing: 12) {
                let v = d.ultimoEstres?.valor
                if vista == .circulo {
                    Velocimetro(v: v, lado: 236).frame(maxWidth: .infinity).padding(.top, 4)
                } else {
                    Portada(v: v.map { F.n($0, 1) } ?? "--", u: "de 3", palabra: v.map { Textos.nivel(estres: $0) } ?? "", c: .ten)
                }
                EstresDia(p: d.estres).frame(height: 180)
                Text(Textos.estres(d)).font(.callout)
                if let t = Textos.provisorio(d) { Label(t, systemImage: "gauge.medium").font(.footnote).foregroundColor(.sub) }
            }
            .tarjeta()
            TituloInfo("Cómo se repartió el día", .estres)
            reparto(d)
            Respirar()
            Text("Estimado con tu pulso y HRV en reposo, contra \(d.estresDias.map { "\($0) días" } ?? "tus días") anteriores con datos. No mide emociones ni diagnostica.").nota().padding(.horizontal, 4)
        }
    }

    private func reparto(_ d: ResumenDia) -> some View {
        let c: [Color] = [.ten.opacity(0.35), .ten.opacity(0.65), .ten, .esf, .pista]
        let q = Array(zip(Textos.reparto(d), c))
        let total = max(1, q.reduce(0) { $0 + $1.0.minutos })
        return VStack(alignment: .leading, spacing: 14) {
            GeometryReader { g in
                HStack(spacing: 3) {
                    ForEach(q.filter { $0.0.minutos > 0 }, id: \.0.nombre) { x, c in
                        RoundedRectangle(cornerRadius: 7, style: .continuous).fill(c).frame(width: max(4, (g.size.width - 12) * x.minutos / total))
                    }
                }
            }
            .frame(height: 20).clipped().accessibilityHidden(true)
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 12) {
                ForEach(q, id: \.0.nombre) { x, c in
                    HStack(alignment: .top, spacing: 9) {
                        Circle().fill(c).frame(width: 12, height: 12).padding(.top, 3)
                        VStack(alignment: .leading) {
                            Text(x.nombre).font(.subheadline).foregroundColor(.sub)
                            Text(F.duracion(x.minutos)).font(.system(.headline, design: .rounded))
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .tarjeta()
    }
}

struct EstresDia: View {
    var p: [PuntoEstres]
    var body: some View {
        // Desde que despierta: la noche se ve en Sueño.
        let fin = p.prefix(64).lastIndex { $0.tipo == .durmiendo }.map { $0 + 1 } ?? 0
        let q = Array(p.dropFirst(fin).drop { $0.tipo == .sinReloj })
        Canvas { g, s in
            let base = s.height - 24, ancho = s.width - 20, n = max(16, q.count), w = ancho / CGFloat(n)
            func y(_ e: Double) -> CGFloat { base - CGFloat(e / 3) * (base - 8) }
            for i in 0...3 {
                var l = Path(); l.move(to: CGPoint(x: 0, y: y(Double(i)))); l.addLine(to: CGPoint(x: ancho, y: y(Double(i))))
                g.stroke(l, with: .color(.linea), lineWidth: 1)
                g.draw(Text("\(i)").font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width - 6, y: y(Double(i))))
            }
            var i = 0
            while i < q.count {
                let t = q[i].tipo
                var j = i
                while j + 1 < q.count, q[j + 1].tipo == t { j += 1 }
                let x = CGFloat(i) * w, largo = CGFloat(j - i + 1) * w
                switch t {
                case .movimiento:
                    g.fill(Path(roundedRect: CGRect(x: x, y: 4, width: largo, height: base - 4), cornerRadius: min(10, largo / 2)), with: .color(.esf.opacity(0.2)))
                    if largo > 66 { g.draw(Text("Movimiento").font(.caption.weight(.semibold)).foregroundColor(.esf), at: CGPoint(x: x + largo / 2, y: 16)) }
                case .sinReloj, .durmiendo:
                    var l = Path(); l.move(to: CGPoint(x: x + 3, y: y(1))); l.addLine(to: CGPoint(x: x + largo - 3, y: y(1)))
                    g.stroke(l, with: .color(.sub), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [0.5, 7]))
                    if largo > 54 { g.draw(Text(t == .sinReloj ? "Sin reloj" : "Durmiendo").font(.caption).foregroundColor(.sub), at: CGPoint(x: x + largo / 2, y: y(1) - 12)) }
                case .quieto:
                    for k in i...j {
                        guard let v = q[k].valor else { continue }
                        g.fill(Path(roundedRect: CGRect(x: CGFloat(k) * w + w * 0.15, y: y(v), width: max(2, w * 0.7), height: base - y(v)), cornerRadius: min(2.4, w * 0.35)), with: .color(.ten.opacity((0.5 + v * 0.25).entre(0.5, 1))))
                    }
                }
                i = j + 1
            }
            let cada = q.count > 56 ? 16 : q.count > 28 ? 12 : 4
            for k in stride(from: 0, to: max(0, q.count - 3), by: cada) {
                g.draw(Text(F.hora(q[k].t)).font(.caption).foregroundColor(.sub), at: CGPoint(x: CGFloat(k) * w, y: s.height - 8), anchor: .leading)
            }
        }
        .accessibilityLabel("Estrés del día, de 0 a 3, cada 15 minutos")
    }
}

/// Un minuto: 4 segundos al inhalar, 6 al exhalar.
struct Respirar: View {
    @State private var inicio: Date?
    @State private var listo = false
    private let vibra = UIImpactFeedbackGenerator(style: .soft)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Respirar 1 minuto").font(.title3.bold())
            if let inicio {
                TimelineView(.animation(minimumInterval: 1 / 30)) { c in
                    let t = c.date.timeIntervalSince(inicio), k = t.truncatingRemainder(dividingBy: 10), dentro = k < 4
                    VStack(spacing: 14) {
                        Circle().fill(Color.ten.opacity(0.3)).overlay(Circle().fill(Color.ten).scaleEffect(0.6))
                            .frame(width: 130, height: 130)
                            .scaleEffect(0.55 + 0.45 * suave(dentro ? k / 4 : 1 - (k - 4) / 6))
                        Text(dentro ? "Inhala por la nariz" : "Exhala despacio").font(.headline)
                        Text("Quedan \(max(0, 60 - Int(t))) s").font(.subheadline).foregroundColor(.sub).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                Text(listo ? "Listo. Muy bien." : "Inhala 4 segundos y exhala 6. Para medir tu HRV de la mañana, usa Respirar en el Watch.").font(.callout).foregroundColor(.sub)
            }
            Button(inicio == nil ? "Empezar" : "Detener") {
                if inicio == nil { listo = false; inicio = Date() } else { inicio = nil }
            }
            .buttonStyle(BotonAncho(c: .ten))
        }
        .tarjeta()
        .task(id: inicio) {
            guard inicio != nil else { return }
            UIApplication.shared.isIdleTimerDisabled = true
            defer { UIApplication.shared.isIdleTimerDisabled = false }
            for _ in 0..<6 {
                vibra.impactOccurred()
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                if Task.isCancelled { return }
                vibra.impactOccurred(intensity: 0.5)
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                if Task.isCancelled { return }
            }
            inicio = nil
            listo = true
        }
        .onDisappear { inicio = nil }
    }

    private func suave(_ x: Double) -> Double { let y = x.entre(0, 1); return y * y * (3 - 2 * y) }
}
