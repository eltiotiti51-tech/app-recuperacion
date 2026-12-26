import SwiftUI

/// Día, semana, mes, seis meses o año.
struct SelectorPeriodo: View {
    @Binding var periodo: Periodo
    /// "-periodo mes" es para las capturas de prueba.
    static let inicial: Periodo = {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-periodo").flatMap { $0 + 1 < a.count ? Periodo(rawValue: a[$0 + 1]) : nil } ?? .dia
    }()

    var body: some View {
        Picker("Período", selection: $periodo) {
            ForEach(Periodo.allCases) { Text($0.letra).accessibilityLabel($0.nombre).tag($0) }
        }
        .pickerStyle(.segmented).padding(.vertical, 4)
    }
}

struct EstiloGrafico {
    var techo: Double
    var piso = 0.0
    var marcas: [(v: Double, t: String)]
    /// Barras de una hora a otra, con el eje hacia abajo. Vacío para barras normales.
    var tramos: [Dia: (a: Double, b: Double, cortes: [(a: Double, b: Double)])] = [:]
    /// Cómo lo dice VoiceOver.
    var leer: (Double) -> String = { F.n($0, 1) }
    var color: (Double) -> Color
}

/// Número grande, gráfico y lo que cada pantalla quiera mostrar de ese período.
struct Explorar<N: View, C: View>: View {
    @EnvironmentObject var e: Estado
    let p: Periodo
    /// Primer día con datos: hasta ahí se puede retroceder.
    let primero: Dia?
    let promedio: String, uno: String
    let valores: [Dia: Double]
    let estilo: EstiloGrafico
    var leyendo = false
    /// Al llegar a meses antiguos pide la lectura larga.
    var antiguos = false
    var pie: (Casilla) -> String? = { _ in nil }
    @ViewBuilder let numero: (Double?) -> N
    @ViewBuilder let contenido: (Int) -> C
    @State private var atras = 0
    @State private var sel: Dia?

    var body: some View {
        let t = p.tramo(atras, hoy: e.hoy), q = p.casillas(atras, hoy: e.hoy, valores)
        let v = valores.filter { $0.key >= t.a && $0.key <= t.b }.map(\.value), media = v.isEmpty ? nil : Est.media(v)
        let c = q.first { $0.a == sel }
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 1) {
                Text(c.map { $0.a == $0.b } == true ? uno : promedio).font(.caption.weight(.semibold)).foregroundColor(.sub)
                numero(c == nil ? media : c?.valor)
                Text(c.map { F.rango($0.a, $0.b) + (pie($0).map { " · " + $0 } ?? "") } ?? F.rango(t.a, t.b)).font(.subheadline.weight(.medium)).foregroundColor(.sub)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            flecha("chevron.left", "Anterior", (primero ?? e.hoy) < t.a) { mover(1) }
            flecha("chevron.right", "Siguiente", atras > 0) { mover(-1) }
        }
        .padding(.horizontal, 4)
        GraficoPeriodo(q: q, media: media, estilo: estilo, nombre: "\(uno.capitalized), \(F.rango(t.a, t.b))", sel: $sel) { mover($0) }.frame(height: 210)
            .task(id: atras) {
                if antiguos, let d = e.resultado?.dias.first?.dia, p.tramo(atras + 1, hoy: e.hoy).a < d { await e.cargarPasados() }
            }
        if leyendo || (antiguos && e.leyendoPasados) {
            HStack(spacing: 8) { ProgressView(); Text("Leyendo tus datos antiguos").nota() }
        }
        contenido(atras)
    }

    private func mover(_ n: Int) {
        let x = atras + n
        guard x >= 0, n < 0 || (primero ?? e.hoy) < p.tramo(atras, hoy: e.hoy).a else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.easeInOut(duration: 0.2)) { atras = x; sel = nil }
    }

    private func flecha(_ i: String, _ t: String, _ activa: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            Image(systemName: i).font(.subheadline.weight(.semibold)).foregroundColor(activa ? .coach : .pista).frame(width: 44, height: 44).background(Color.tarjeta, in: Circle())
        }
        .disabled(!activa).accessibilityLabel(t)
    }
}

/// Barras con la escala a la derecha. Tocar una la elige; deslizar cambia de período.
struct GraficoPeriodo: View {
    let q: [Casilla], media: Double?, estilo: EstiloGrafico, nombre: String
    @Binding var sel: Dia?
    let mover: (Int) -> Void

    var body: some View {
        let invertido = !estilo.tramos.isEmpty
        GeometryReader { geo in
            let ancho = geo.size.width - (estilo.marcas.map(\.t.count).max() ?? 2 > 3 ? 44 : 32), n = max(1, q.count), w = ancho / CGFloat(n)
            Canvas { g, s in
                let base = s.height - 20
                func y(_ v: Double) -> CGFloat {
                    let f = CGFloat((v - estilo.piso) / max(1e-6, estilo.techo - estilo.piso))
                    return invertido ? 8 + f * (base - 8) : base - f * (base - 8)
                }
                for m in estilo.marcas {
                    var l = Path(); l.move(to: CGPoint(x: 0, y: y(m.v))); l.addLine(to: CGPoint(x: ancho, y: y(m.v)))
                    g.stroke(l, with: .color(.linea), lineWidth: 1)
                    g.draw(Text(m.t).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width, y: y(m.v)), anchor: .trailing)
                }
                for (i, c) in q.enumerated() {
                    let x = CGFloat(i) * w, k = min(w * 0.62, 30), viva = sel == nil || sel == c.a
                    if !c.etiqueta.isEmpty {
                        var l = Path(); l.move(to: CGPoint(x: x, y: 8)); l.addLine(to: CGPoint(x: x, y: s.height))
                        g.stroke(l, with: .color(.linea), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        // La última puede no tener espacio para su texto.
                        if x < ancho - 14 || n <= 12 { g.draw(Text(c.etiqueta).font(.caption).foregroundColor(.sub), at: CGPoint(x: x + 4, y: s.height - 7), anchor: .leading) }
                    }
                    guard let v = c.valor else { continue }
                    if invertido {
                        guard let t = estilo.tramos[c.a] else { continue }
                        let r = CGRect(x: x + (w - k) / 2, y: y(t.a), width: k, height: max(4, y(t.b) - y(t.a)))
                        g.fill(Path(roundedRect: r, cornerRadius: min(6, k * 0.35)), with: .color(estilo.color(v).opacity(viva ? 1 : 0.35)))
                        for z in t.cortes { g.fill(Path(CGRect(x: r.minX, y: y(z.a), width: k, height: max(2, y(z.b) - y(z.a)))), with: .color(.mal.opacity(viva ? 1 : 0.35))) }
                    } else {
                        let h = max(3, base - y(v))
                        g.fill(Path(roundedRect: CGRect(x: x + (w - k) / 2, y: base - h, width: k, height: h), cornerRadius: min(5, k * 0.3)), with: .color(estilo.color(v).opacity(viva ? 1 : 0.35)))
                    }
                }
                if sel == nil, !invertido, let m = media {
                    var l = Path(); l.move(to: CGPoint(x: 0, y: y(m))); l.addLine(to: CGPoint(x: ancho, y: y(m)))
                    g.stroke(l, with: .color(.primary), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [1, 5]))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { p in
                let i = Int(p.x / w)
                guard i >= 0, i < q.count, q[i].valor != nil else { sel = nil; return }
                UISelectionFeedbackGenerator().selectionChanged()
                sel = sel == q[i].a ? nil : q[i].a
            }
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { v in
                guard abs(v.translation.width) > 50, abs(v.translation.width) > 1.5 * abs(v.translation.height) else { return }
                mover(v.translation.width > 0 ? 1 : -1)
            })
        }
        .accessibilityElement()
        .accessibilityLabel(nombre)
        .accessibilityValue(q.compactMap { c in c.valor.map { "\(F.rango(c.a, c.b)): \(estilo.leer($0))" } }.joined(separator: ", "))
        .accessibilityAdjustableAction { mover($0 == .increment ? -1 : 1) }
    }
}

struct Tendencia: View {
    let sube: Bool, c: Color, t: String
    var body: some View {
        Titulo("Tendencia")
        HStack(spacing: 13) {
            Icono(n: sube ? "arrow.up" : "arrow.down", c: c)
            Text(t).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
        .tarjeta()
    }
}

struct SinDatos: View {
    let t: String
    var body: some View { Text(t).font(.callout).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true).tarjeta() }
}

/// Una barra repartida en partes y su leyenda debajo.
struct Reparto: View {
    let q: [(n: String, v: Double, t: String, c: Color)]
    var body: some View {
        VStack(spacing: 11) {
            GeometryReader { g in
                let z = q.indices.filter { q[$0].v > 0 }, total = max(1e-6, z.reduce(0) { $0 + q[$1].v }), libre = g.size.width - CGFloat(max(0, z.count - 1)) * 2
                HStack(spacing: 2) { ForEach(z, id: \.self) { i in RoundedRectangle(cornerRadius: 4).fill(q[i].c).frame(width: max(3, libre * CGFloat(q[i].v / total))) } }
            }
            .frame(height: 14).clipped().accessibilityHidden(true)
            HStack(alignment: .top, spacing: 4) {
                ForEach(q.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Circle().fill(q[i].c).frame(width: 9, height: 9)
                            Text(q[i].n).font(.caption.weight(.semibold)).foregroundColor(.sub)
                        }
                        Text(q[i].t).font(.system(.callout, design: .rounded).weight(.semibold))
                    }
                    .lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// Dato con duración, para las rejillas.
struct DatoTiempo: View {
    let n: String, m: Double
    init(_ n: String, _ m: Double) { (self.n, self.m) = (n, m) }
    var body: some View {
        VStack(alignment: .leading, spacing: 1) { Text(n).font(.subheadline).foregroundColor(.sub); Tiempo(m: m, t: 25) }.accessibilityElement(children: .combine)
    }
}
