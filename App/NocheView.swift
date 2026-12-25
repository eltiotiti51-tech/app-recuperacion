import SwiftUI

/// La noche con su pulso: se desliza el dedo para ver la hora y se detiene en cada marca.
struct RecorrerNoche: View {
    @EnvironmentObject var e: Estado
    let n: Noche, dia: Dia
    @Binding var sel: Double?
    /// Decide con el primer movimiento si es para recorrer o para bajar por la pantalla.
    @State private var horizontal: Bool?
    private let toque = UISelectionFeedbackGenerator()

    private var pulso: [Muestra] { Array((e.datos?.pulso ?? []).corte(n.a, n.b) { $0.t }) }

    var body: some View {
        let p = pulso
        VStack(alignment: .leading, spacing: 8) {
            if p.count >= 10 {
                if let t = sel, let m = p.min(by: { abs($0.t - t) < abs($1.t - t) }) {
                    HStack(alignment: .lastTextBaseline, spacing: 8) {
                        Text(F.hora(t)).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                        Text("\(F.n(m.v)) lpm").font(.callout.weight(.semibold)).foregroundColor(.sub)
                    }
                } else {
                    Text("Desliza el dedo para ver la hora y tu pulso.").nota().frame(minHeight: 34)
                }
            }
            GeometryReader { g in
                let w = g.size.width, alto: CGFloat = p.count >= 10 ? 84 : 0
                ZStack(alignment: .topLeading) {
                    if alto > 0 { curva(p).frame(height: alto) }
                    Tira(n: n).frame(height: 24).offset(y: alto + (alto > 0 ? 8 : 0))
                    if let t = sel, alto > 0 {
                        Capsule().fill(Color.primary).frame(width: 2, height: alto + 36).offset(x: CGFloat((t - n.a) / (n.b - n.a)) * w - 1)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { mover($0.x, w) }
                .simultaneousGesture(DragGesture(minimumDistance: 6).onChanged { v in
                    if horizontal == nil { horizontal = abs(v.translation.width) > abs(v.translation.height) }
                    if horizontal == true { mover(v.location.x, w) }
                }.onEnded { _ in horizontal = nil })
            }
            .frame(height: p.count >= 10 ? 118 : 24)
            .accessibilityElement().accessibilityLabel("Tu noche, hora a hora").accessibilityValue(sel.map { F.hora($0) } ?? "")
            .accessibilityAdjustableAction { d in sel = min(n.b, max(n.a, (sel ?? n.a) + (d == .increment ? 600 : -600))) }
        }
    }

    private func mover(_ x: CGFloat, _ w: CGFloat) {
        guard w > 0 else { return }
        let s = n.b - n.a
        var t = n.a + Double(min(max(0, x / w), 1)) * s
        let marcas = RespuestasNoche.puntos(n, e.registro.despertares?[dia] ?? []).map(\.t)
        if let m = marcas.min(by: { abs($0 - t) < abs($1 - t) }), abs(m - t) < 9 / Double(w) * s {
            if sel != m { toque.selectionChanged() }
            t = m
        } else { t = (t / 60).rounded() * 60 }
        sel = t
    }

    private func curva(_ p: [Muestra]) -> some View {
        Canvas { g, s in
            let lo = p.map(\.v).min()! - 2, hi = max(p.map(\.v).max()! + 2, lo + 15)
            var c = Path(), antes: Double?
            for m in p {
                let q = CGPoint(x: CGFloat((m.t - n.a) / (n.b - n.a)) * s.width, y: s.height - 2 - CGFloat((m.v - lo) / (hi - lo)) * (s.height - 4))
                if let a = antes, m.t - a < 1500 { c.addLine(to: q) } else { c.move(to: q) }
                antes = m.t
            }
            g.stroke(c, with: .color(.edad), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}

/// Pregunta por el momento elegido y muestra la lista de la noche.
struct RespuestasNoche: View {
    @EnvironmentObject var e: Estado
    let n: Noche, dia: Dia
    @Binding var sel: Double?

    struct Punto: Identifiable { var id: Double { t }; var t: Double; var r: Despertar? }

    /// Marcas de Zenit y despertares agregados, en orden.
    static func puntos(_ n: Noche, _ q: [Despertar]) -> [Punto] {
        var libres = q
        var p: [Punto] = (n.inquietos ?? []).map { m in
            let c = (((m.a + m.b) / 2) / 60).rounded() * 60
            guard let i = libres.firstIndex(where: { $0.t >= m.a - 600 && $0.t <= m.b + 600 && !$0.agregado }) else { return Punto(t: c, r: nil) }
            let r = libres.remove(at: i)
            return Punto(t: r.t, r: r)
        }
        p += libres.map { Punto(t: $0.t, r: $0) }
        return p.sorted { $0.t < $1.t }
    }

    var body: some View {
        let q = RespuestasNoche.puntos(n, e.registro.despertares?[dia] ?? [])
        VStack(alignment: .leading, spacing: 12) {
            if let t = sel {
                if let x = q.first(where: { $0.t == t }) { pregunta(x) } else {
                    Button("Desperté cerca de las \(F.hora(t))") { e.responder(dia, t, Despertar(t: t, respuesta: .si, minutos: 5, agregado: true)) }
                        .buttonStyle(BotonAncho(c: .sue, lleno: false))
                }
            }
            if !q.isEmpty {
                VStack(spacing: 0) {
                    ForEach(q) { x in
                        Raya()
                        Button { sel = x.t } label: {
                            HStack {
                                Text(F.hora(x.t)).font(.callout.weight(.semibold)).monospacedDigit().foregroundColor(.primary)
                                Spacer()
                                Text(x.r.map(Textos.respuesta) ?? "Responder").font(.subheadline).foregroundColor(x.r == nil ? .sue : x.r?.respuesta == .si ? .mal : .sub)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if let r = e.resultado, let a = r.aciertos, let t = Textos.aciertos(a, r.subida ?? Inquietud.subida) { Text(t).nota().fixedSize(horizontal: false, vertical: true) }
        }
    }

    private func pregunta(_ x: Punto) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Despertaste cerca de las \(F.hora(x.t))?").font(.callout.weight(.semibold))
            if x.r?.agregado == true {
                Button("Quitar este despertar") { e.responder(dia, x.t, nil); sel = nil }.font(.subheadline).foregroundColor(.sue).frame(minHeight: 36)
            } else {
                HStack(spacing: 8) {
                    opcion("Sí", x.r?.respuesta == .si) { poner(x, .si, x.r?.minutos ?? 5) }
                    opcion("No", x.r?.respuesta == .no) { poner(x, .no, nil) }
                    opcion("No sé", x.r?.respuesta == .nose) { poner(x, .nose, nil) }
                }
            }
            if x.r?.respuesta == .si {
                Text("¿Cuánto rato, más o menos?").nota()
                HStack(spacing: 8) {
                    ForEach([5, 15, 30, 60], id: \.self) { m in opcion(F.duracion(Double(m)), x.r?.minutos == m) { poner(x, .si, m) } }
                }
            }
        }
    }

    private func poner(_ x: Punto, _ r: Despertar.Respuesta, _ m: Int?) {
        e.responder(dia, x.t, Despertar(t: x.t, respuesta: r, minutos: m, agregado: x.r?.agregado ?? false))
    }

    private func opcion(_ t: String, _ si: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Text(t).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).foregroundColor(si ? .sobre : .primary)
                .frame(maxWidth: .infinity, minHeight: 44).background(si ? Color.sue : .pista, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(.plain).accessibilityAddTraits(si ? .isSelected : [])
    }
}
