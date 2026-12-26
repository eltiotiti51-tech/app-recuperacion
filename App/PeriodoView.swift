import SwiftUI

/// Esfuerzo de una semana, un mes, seis meses o un año.
struct PeriodoView: View {
    @EnvironmentObject var e: Estado
    let p: Periodo
    @State private var atras = 0
    @State private var sel: Dia?

    var body: some View {
        let cargas = e.cargas, b = Balance(p, atras, hoy: e.hoy, cargas)
        cabecera(b, hayAntes: (cargas.first { $0.esfuerzo != nil }?.dia ?? e.hoy) < b.a)
        GraficoEsfuerzo(b: b, sel: $sel) { mover($0) }.frame(height: 210)
        if e.leyendoAntiguos {
            HStack(spacing: 8) { ProgressView(); Text("Leyendo tus entrenamientos antiguos").nota() }
        }
        if b.entrenamientos.isEmpty {
            Text("No hay entrenamientos en estas fechas.").font(.callout).foregroundColor(.sub).tarjeta()
        } else if p == .semana {
            zonas(b); lista(b); resumen(b)
        } else {
            resumen(b); zonas(b); lista(b)
        }
    }

    private func mover(_ n: Int) {
        let x = atras + n
        guard x >= 0, n < 0 || (e.cargas.first { $0.esfuerzo != nil }?.dia ?? e.hoy) < p.tramo(atras, hoy: e.hoy).a else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.easeInOut(duration: 0.2)) { atras = x; sel = nil }
    }

    private func cabecera(_ b: Balance, hayAntes: Bool) -> some View {
        let c = b.casillas.first { $0.a == sel }, v = c == nil ? b.promedio : c?.valor
        return HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 1) {
                Text(c.map { $0.a == $0.b } == true ? "ESFUERZO" : "PROMEDIO DIARIO").font(.caption.weight(.semibold)).foregroundColor(.sub)
                Numero(v.map { F.n($0, 1) } ?? "--", "de 21", 40)
                Text(c.map { F.rango($0.a, $0.b) } ?? F.rango(b.a, b.b)).font(.subheadline.weight(.medium)).foregroundColor(.sub)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            flecha("chevron.left", "Anterior", hayAntes) { mover(1) }
            flecha("chevron.right", "Siguiente", atras > 0) { mover(-1) }
        }
        .padding(.horizontal, 4)
    }

    private func flecha(_ i: String, _ t: String, _ activa: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Image(systemName: i).font(.subheadline.weight(.semibold)).foregroundColor(activa ? .coach : .pista).frame(width: 44, height: 44).background(Color.tarjeta, in: Circle())
        }
        .disabled(!activa).accessibilityLabel(t)
    }

    @ViewBuilder private func resumen(_ b: Balance) -> some View {
        Titulo("Resumen")
        Rejilla {
            Dato("Entrenamientos", "\(b.entrenamientos.count)")
            VStack(alignment: .leading, spacing: 1) { Text("Tiempo").font(.subheadline).foregroundColor(.sub); Tiempo(m: b.minutos, t: 25) }.accessibilityElement(children: .combine)
            if b.tonelaje > 0 { Dato("Tonelaje", F.miles(b.tonelaje), "kg") }
            if b.km > 0 { Dato("Distancia", F.n(b.km, b.km < 100 ? 1 : 0), "km") }
        }
        .tarjeta()
        if let t = Balance.tendencia(p, atras, hoy: e.hoy, e.cargas, e.registro) {
            Titulo("Tendencia")
            HStack(spacing: 13) {
                Icono(n: t.sube ? "arrow.up" : "arrow.down", c: t.sube ? .rec : .coach)
                Text(t.texto).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            .tarjeta()
        }
    }

    @ViewBuilder private func zonas(_ b: Balance) -> some View {
        if b.zonas.reduce(0, +) >= 1 {
            Titulo("Zonas al entrenar")
            VStack(spacing: 11) {
                ZonasBarra(z: b.zonas).frame(height: 14)
                HStack(alignment: .top, spacing: 4) {
                    ForEach(0..<5, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Zona \(i + 1)").font(.caption.weight(.semibold)).foregroundColor(ZonaPulso.color(i))
                            Text(F.breve(b.zonas[i])).font(.system(.footnote, design: .rounded).weight(.semibold))
                        }
                        .lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .tarjeta()
        }
    }

    @ViewBuilder private func lista(_ b: Balance) -> some View {
        HStack(alignment: .lastTextBaseline) {
            Titulo("Entrenamientos")
            Spacer()
            NavigationLink(value: Ruta.entrenamientos) { Text("Ver todo").font(.callout).foregroundColor(.coach) }.padding(.trailing, 6)
        }
        ListaActividades(q: Array(b.entrenamientos.prefix(5)), fecha: p == .semana ? .semana : .corta)
    }
}

/// Barras con la escala a la derecha. Tocar una la elige; deslizar cambia de período.
struct GraficoEsfuerzo: View {
    let b: Balance
    @Binding var sel: Dia?
    let mover: (Int) -> Void

    var body: some View {
        GeometryReader { geo in
            let ancho = geo.size.width - 28, n = max(1, b.casillas.count), w = ancho / CGFloat(n)
            Canvas { g, s in
                let base = s.height - 20
                func y(_ v: Double) -> CGFloat { base - CGFloat(v / 21) * (base - 8) }
                for v in [0.0, 7, 14, 21] {
                    var l = Path(); l.move(to: CGPoint(x: 0, y: y(v))); l.addLine(to: CGPoint(x: ancho, y: y(v)))
                    g.stroke(l, with: .color(.linea), lineWidth: 1)
                    g.draw(Text(F.n(v)).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width, y: y(v)), anchor: .trailing)
                }
                for (i, c) in b.casillas.enumerated() {
                    let x = CGFloat(i) * w
                    if !c.etiqueta.isEmpty {
                        var l = Path(); l.move(to: CGPoint(x: x, y: 8)); l.addLine(to: CGPoint(x: x, y: s.height))
                        g.stroke(l, with: .color(.linea), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        // La última puede no tener espacio para su texto.
                        if x < ancho - 14 || n <= 12 { g.draw(Text(c.etiqueta).font(.caption).foregroundColor(.sub), at: CGPoint(x: x + 4, y: s.height - 7), anchor: .leading) }
                    }
                    if let v = c.valor {
                        let h = max(3, base - y(v)), k = min(w * 0.62, 30)
                        g.fill(Path(roundedRect: CGRect(x: x + (w - k) / 2, y: base - h, width: k, height: h), cornerRadius: min(5, k * 0.3)),
                               with: .color(.esf.opacity(sel == nil || sel == c.a ? 1 : 0.35)))
                    }
                }
                if sel == nil, let m = b.promedio {
                    var l = Path(); l.move(to: CGPoint(x: 0, y: y(m))); l.addLine(to: CGPoint(x: ancho, y: y(m)))
                    g.stroke(l, with: .color(.primary), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [1, 5]))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { p in
                let i = Int(p.x / w)
                guard i >= 0, i < b.casillas.count, b.casillas[i].valor != nil else { sel = nil; return }
                UISelectionFeedbackGenerator().selectionChanged()
                sel = sel == b.casillas[i].a ? nil : b.casillas[i].a
            }
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
                guard abs(v.translation.width) > 50, abs(v.translation.width) > 1.5 * abs(v.translation.height) else { return }
                mover(v.translation.width > 0 ? 1 : -1)
            })
        }
        .accessibilityElement()
        .accessibilityLabel("Esfuerzo, \(F.rango(b.a, b.b))")
        .accessibilityValue(b.casillas.compactMap { c in c.valor.map { "\(F.rango(c.a, c.b)): \(F.n($0, 1))" } }.joined(separator: ", "))
        .accessibilityAdjustableAction { mover($0 == .increment ? -1 : 1) }
    }
}
