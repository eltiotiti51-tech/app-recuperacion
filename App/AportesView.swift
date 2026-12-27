import SwiftUI

/// Qué movió la recuperación de hoy, en círculo o paso a paso.
struct AportesView: View {
    let d: ResumenDia
    @AppStorage("vistaAportes") private var pasos = false
    @State private var foco: String? = {
        // "-parte HRV" es para las capturas de prueba.
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-parte").flatMap { $0 + 1 < a.count ? (a[$0 + 1] == "Pulso" ? "Pulso en reposo" : a[$0 + 1]) : nil }
    }()

    static func color(_ n: String) -> Color { n == "HRV" ? .rec : n == "Sueño" ? .sue : n.isEmpty ? .sub : .edad }

    var body: some View {
        let q = ParteRecuperacion.lista(d), r = d.recuperacion ?? 0
        Picker("Vista", selection: $pasos) { Text("Círculo").tag(false); Text("Paso a paso").tag(true) }.pickerStyle(.segmented)
        if pasos { PasoAPaso(q: q, r: r) } else { circulo(q, r) }
    }

    private func elegir(_ n: String?) {
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.easeInOut(duration: 0.22)) { foco = foco == n ? nil : n }
    }

    @ViewBuilder private func circulo(_ q: [ParteRecuperacion], _ r: Double) -> some View {
        let x = q.first { $0.nombre == foco }
        titular(x, r).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4).padding(.top, 4)
        AnilloPartes(q: q, foco: foco, elegir: elegir) {
            if let x {
                VStack(spacing: 2) {
                    Numero(x.cuenta ? F.signo(Double(x.puntos)) : "--", "", 50, !x.cuenta ? .sub : x.puntos < 0 ? .mal : .primary)
                    Text(x.corto).font(.subheadline.weight(.semibold)).foregroundColor(x.cuenta ? AportesView.color(x.nombre) : .sub)
                    Text(x.peso.map { "hoy pesa \(F.n($0 * 100)) %" } ?? "hoy no cuenta").font(.caption).foregroundColor(.sub)
                }
            } else { Centro(F.n(r), "%", Textos.nivel(recuperacion: r), t: 54, c: .recuperacion(r)) }
        }
        .frame(maxWidth: .infinity).tarjeta()
        HStack(alignment: .top, spacing: 9) {
            ForEach(q) { p in
                Button { elegir(p.nombre) } label: { Tarjetita(p: p, elegida: foco == p.nombre) }.buttonStyle(.plain)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        if let x { Detalle(p: x) } else {
            Text("Toca una parte para ver el detalle." + (q.contains { !$0.cuenta } ? " Lo punteado hoy no cuenta, así que lo demás pesa más." : "")).nota().padding(.horizontal, 4)
        }
    }

    private func titular(_ x: ParteRecuperacion?, _ r: Double) -> Text {
        if let x { return Text(x.frase) }
        let t = ParteRecuperacion.titular(r)
        let k = r.rounded() - Aportes.normal.rounded()
        return Text(t.antes) + Text(t.clave).foregroundColor(k < 0 ? .mal : .rec) + Text(t.despues)
    }
}

/// Arcos según el peso de cada parte, con su ícono al comienzo. Lo que hoy no cuenta va punteado.
struct AnilloPartes<C: View>: View {
    let q: [ParteRecuperacion], foco: String?
    let elegir: (String?) -> Void
    @ViewBuilder var centro: C
    private let lado: CGFloat = 236, ancho: CGFloat = 26

    private var tramos: [(p: ParteRecuperacion, a: Double, b: Double)] {
        var a = 0.0
        return q.map { x in
            defer { a += x.pesoNormal }
            return (x, a + 0.028, a + x.pesoNormal - 0.028)
        }
    }

    private func punto(_ f: Double) -> CGSize {
        let t = (f - 0.25) * 2 * .pi, r = Double(lado - ancho) / 2
        return CGSize(width: cos(t) * r, height: sin(t) * r)
    }

    var body: some View {
        ZStack {
            ForEach(tramos, id: \.p.id) { t in
                let c = AportesView.color(t.p.nombre), apagada = foco != nil && foco != t.p.nombre
                Group {
                    if t.p.cuenta {
                        arco(t.a, t.b, c.opacity(0.22))
                        arco(t.a, t.a + (t.b - t.a) * t.p.nivel.entre(0.01, 1), c)
                        Image(systemName: t.p.icono).font(.system(size: 13, weight: .bold)).foregroundColor(.sobre).offset(punto(t.a))
                    } else {
                        Circle().trim(from: t.a, to: t.b).stroke(Color.sub, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.1, 8])).rotationEffect(.degrees(-90)).padding(ancho / 2)
                        Image(systemName: t.p.icono).font(.system(size: 14, weight: .bold)).foregroundColor(.sub).frame(width: 30, height: 30).background(Color.tarjeta, in: Circle()).offset(punto((t.a + t.b) / 2))
                    }
                }
                .opacity(apagada ? 0.3 : 1)
            }
            centro.frame(width: 150)
        }
        .frame(width: lado, height: lado).contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in
            let x = Double(p.x - lado / 2), y = Double(p.y - lado / 2), r = (x * x + y * y).squareRoot()
            guard r > Double(lado) / 2 - 44, r < Double(lado) / 2 + 14 else { elegir(nil); return }
            var f = atan2(y, x) / (2 * .pi) + 0.25
            if f < 0 { f += 1 }
            elegir(tramos.first { f >= $0.a - 0.028 && f < $0.b + 0.028 }?.p.nombre)
        }
        .accessibilityElement(children: .combine)
    }

    private func arco(_ a: Double, _ b: Double, _ c: Color) -> some View {
        Circle().trim(from: a, to: b).stroke(c, style: StrokeStyle(lineWidth: ancho, lineCap: .round)).rotationEffect(.degrees(-90)).padding(ancho / 2)
    }
}

private struct Tarjetita: View {
    let p: ParteRecuperacion, elegida: Bool
    var body: some View {
        let c: Color = p.cuenta ? AportesView.color(p.nombre) : .sub
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: p.icono).font(.system(size: 17, weight: .semibold)).foregroundColor(c).frame(height: 22)
            Numero(p.cuenta ? F.signo(Double(p.puntos)) : "--", "", 22, !p.cuenta ? .sub : p.puntos < 0 ? .mal : .primary).padding(.top, 2)
            Text(p.corto).font(.footnote.weight(.semibold))
            Text(p.breve).font(.caption).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(12)
        .background(Color.tarjeta, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(elegida ? c : .clear, lineWidth: 2))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine).accessibilityAddTraits(elegida ? [.isButton, .isSelected] : .isButton)
    }
}

/// El valor de hoy sobre el rango propio.
private struct Detalle: View {
    let p: ParteRecuperacion
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(p.titulo).font(.callout.weight(.semibold))
                Spacer()
                Numero(p.valor.map { F.n($0) } ?? "--", p.valor == nil ? "" : p.unidad, 24)
            }
            if let v = p.valor, let r = p.rango {
                let c = AportesView.color(p.nombre), aire = max(1, r.alto - r.bajo) * 0.6, lo = min(r.bajo, v) - aire, hi = max(r.alto, v) + aire
                Canvas { g, s in
                    func x(_ z: Double) -> CGFloat { 10 + CGFloat((z - lo) / (hi - lo)) * (s.width - 20) }
                    g.fill(Path(roundedRect: CGRect(x: 0, y: 8, width: s.width, height: 10), cornerRadius: 5), with: .color(.pista))
                    g.fill(Path(roundedRect: CGRect(x: x(r.bajo), y: 8, width: x(r.alto) - x(r.bajo), height: 10), cornerRadius: 5), with: .color(c.opacity(0.42)))
                    g.fill(Path(ellipseIn: CGRect(x: x(v) - 13, y: 0, width: 26, height: 26)), with: .color(.tarjeta))
                    g.fill(Path(ellipseIn: CGRect(x: x(v) - 10, y: 3, width: 20, height: 20)), with: .color(c))
                    g.draw(Text(F.n(r.bajo)).font(.caption).foregroundColor(.sub), at: CGPoint(x: x(r.bajo), y: 38))
                    g.draw(Text(p.franja).font(.caption), at: CGPoint(x: (x(r.bajo) + x(r.alto)) / 2, y: 38))
                    g.draw(Text(F.n(r.alto)).font(.caption).foregroundColor(.sub), at: CGPoint(x: x(r.alto), y: 38))
                }
                .frame(height: 46).accessibilityElement().accessibilityLabel("Tu rango: \(F.n(r.bajo)) a \(F.n(r.alto))")
            }
            Text(p.explica).font(.subheadline).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true)
        }
        .tarjeta()
    }
}

/// Una sola barra de 0 a 100: parte en un día normal, crece con lo que sumó y retrocede con lo que restó.
struct PasoAPaso: View {
    let q: [ParteRecuperacion], r: Double

    var body: some View {
        Text("De un día normal a hoy.").font(.title3.weight(.semibold)).padding(.horizontal, 4).padding(.top, 4)
        barra.tarjeta()
        VStack(spacing: 0) {
            fila("calendar", .sub, "Un día normal tuyo", "Todo en lo habitual", "\(Int(Aportes.normal.rounded()))", .primary)
            ForEach(q) { p in
                Raya()
                fila(p.icono, p.cuenta ? AportesView.color(p.nombre) : .sub, p.nombre, detalle(p), p.cuenta ? F.signo(Double(p.puntos)) : "--", !p.cuenta ? .sub : p.puntos < 0 ? .mal : AportesView.color(p.nombre))
            }
        }
        .lista()
    }

    private func detalle(_ p: ParteRecuperacion) -> String {
        p.cuenta ? [p.valor.map { "\(F.n($0)) \(p.unidad)" }, p.breve.isEmpty ? nil : p.breve.lowercased()].compactMap { $0 }.joined(separator: ", ") : "Hoy no cuenta. " + p.breve
    }

    private func fila(_ i: String, _ c: Color, _ n: String, _ d: String, _ v: String, _ cv: Color) -> some View {
        HStack(spacing: 12) {
            Icono(n: i, c: c, lado: 38)
            VStack(alignment: .leading, spacing: 1) { Text(n).font(.callout.weight(.semibold)); Text(d).nota() }
            Spacer(minLength: 4)
            Numero(v, "", 21, cv)
        }
        .padding(.vertical, 11).accessibilityElement(children: .combine)
    }

    private var barra: some View {
        let t = TramoBarra.lista(q)
        return GeometryReader { g in BarraPasos(t: t, r: r.rounded(), w: g.size.width) }
            .frame(height: 100)
            .accessibilityElement().accessibilityLabel("De \(t[0].puntos) a \(F.n(r))")
    }
}

private struct BarraPasos: View {
    let t: [TramoBarra], r: Double, w: CGFloat

    private func x(_ v: Double) -> CGFloat { CGFloat(v.entre(0, 100) / 100) * w }
    private func ancho(_ i: Int) -> CGFloat {
        let bruto: CGFloat = x(t[i].b) - x(t[i].a)
        return max(3, i == 0 ? bruto : bruto - 2)
    }

    var body: some View {
        let fin: CGFloat = x(r), rotulo: CGFloat = min(max(fin - 35, -8), w - 62)
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11).fill(Color.pista).frame(width: w, height: 40).offset(y: 24)
            ForEach(t.indices, id: \.self) { i in tramo(i) }
            ForEach(t.indices, id: \.self) { i in etiqueta(i) }
            Capsule().fill(Color.primary).frame(width: 3, height: 52).offset(x: fin - 0.5, y: 20)
            Text("\(F.n(r)) %").font(.system(.headline, design: .rounded)).fixedSize().frame(width: 70).offset(x: rotulo, y: 76)
            if r > 14 { Text("0").font(.caption).foregroundColor(.sub).offset(y: 70) }
            if r < 86 { Text("100").font(.caption).foregroundColor(.sub).frame(width: w, alignment: .trailing).offset(y: 70) }
        }
    }

    private func tramo(_ i: Int) -> some View {
        let k: CGFloat = ancho(i), desde: CGFloat = x(t[i].a) + (i == 0 ? 0 : 2)
        return TramoVista(s: t[i], base: i == 0, ancho: k).frame(width: k, height: 40).offset(x: desde, y: 24)
    }

    @ViewBuilder private func etiqueta(_ i: Int) -> some View {
        if i > 0, ancho(i) >= 20 {
            let medio: CGFloat = (x(t[i].a) + x(t[i].b)) / 2
            Text(F.signo(Double(t[i].puntos))).font(.system(.footnote, design: .rounded).weight(.bold)).foregroundColor(t[i].puntos < 0 ? .mal : AportesView.color(t[i].nombre))
                .fixedSize().frame(width: 44).offset(x: medio - 21, y: 2)
        }
    }
}

private struct TramoVista: View {
    let s: TramoBarra, base: Bool, ancho: CGFloat
    var body: some View {
        let c: Color = AportesView.color(s.nombre), resta = s.puntos < 0, forma = RoundedRectangle(cornerRadius: base ? 11 : 5)
        ZStack {
            if resta {
                // Lo que se pierde: se borra de la barra y queda solo el contorno.
                forma.fill(Color.tarjeta)
                forma.fill(c.opacity(0.22))
                forma.strokeBorder(c, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            } else {
                forma.fill(c)
            }
            HStack(spacing: 6) {
                if ancho >= 15 { Image(systemName: s.icono).font(.system(size: min(15, ancho * 0.5), weight: .bold)) }
                if base { Text("\(s.puntos)").font(.system(.callout, design: .rounded).weight(.bold)) }
            }
            .foregroundColor(resta ? c : .sobre)
        }
    }
}
