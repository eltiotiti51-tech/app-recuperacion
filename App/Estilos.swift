import SwiftUI

/// Cómo se ve cada puntaje. Se elige en Ajustes.
enum EstiloRecuperacion: String, CaseIterable { case circulo, barras
    var nombre: String { self == .circulo ? "Círculo" : "Barras" }
}
enum EstiloEstres: String, CaseIterable { case barras, curva
    var nombre: String { self == .barras ? "Barras" : "Curva" }
}

extension Color {
    static func estres(_ e: Double) -> Color { e < 1 ? .ten : e < 2 ? .ojo : .mal }
}

/// Se cierra como una batería. La marca blanca es tu promedio.
struct Circulo: View {
    let v: Double?
    let promedio: Double?
    let c: Color
    let lado: CGFloat
    @Environment(\.accessibilityReduceMotion) private var quieto
    @State private var lleno: Double

    init(v: Double?, promedio: Double?, c: Color, lado: CGFloat) {
        self.v = v
        self.promedio = promedio
        self.c = c
        self.lado = lado
        _lleno = State(initialValue: 0)
    }

    var body: some View {
        let g = lado * 0.105
        ZStack {
            Circle().stroke(Color.pista, lineWidth: g)
            Circle().trim(from: 0, to: lleno / 100).stroke(c, style: StrokeStyle(lineWidth: g, lineCap: .round)).rotationEffect(.degrees(-90))
            if let promedio {
                Capsule().fill(Color.primary).frame(width: 3.5, height: g + 7)
                    .overlay(Capsule().stroke(Color.tarjeta, lineWidth: 1.5))
                    .offset(y: -(lado - g) / 2).rotationEffect(.degrees(promedio * 3.6))
            }
            Numero(v.map { F.n($0) } ?? "--", "%", lado * 0.3, v == nil ? .sub : .primary).padding(.horizontal, g * 1.6)
        }
        .padding(g / 2).frame(width: lado, height: lado)
        .onAppear { llenar() }
        .onChange(of: v) { _ in llenar() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Recuperación").accessibilityValue(v.map { "\(F.n($0)) por ciento" } ?? "Sin datos")
    }

    private func llenar() {
        withAnimation(quieto ? nil : .easeOut(duration: 0.9)) { lleno = (v ?? 0).entre(0, 100) }
    }
}

/// Dato chico con su nombre, para comparar.
struct Dato: View {
    var n: String, v: String, u: String, junto = false
    var body: some View {
        Group {
            if junto {
                HStack(alignment: .firstTextBaseline) { Text(n).font(.subheadline).foregroundColor(.sub); Spacer(minLength: 6); Numero(v, u, 19) }
            } else {
                VStack(spacing: 2) { Numero(v, u, 23); Text(n).nota() }.frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// El estrés como una línea que cambia de color con el nivel. El movimiento va aparte, abajo.
struct EstresCurva: View {
    var p: [PuntoEstres], chico = false
    var body: some View {
        let fin = p.prefix(64).lastIndex { $0.tipo == .durmiendo }.map { $0 + 1 } ?? 0
        let q = Array(p.dropFirst(fin).drop { $0.tipo == .sinReloj })
        Canvas { g, s in
            let lado: CGFloat = chico ? 0 : 46, pie: CGFloat = chico ? 12 : 42
            let base = s.height - pie, arriba: CGFloat = chico ? 4 : 6, ancho = s.width - lado
            let w = ancho / CGFloat(max(16, q.count)), grueso: CGFloat = chico ? 2.6 : 3.5
            func y(_ e: Double) -> CGFloat { base - CGFloat(e.entre(0, 3) / 3) * (base - arriba) }
            func x(_ i: Int) -> CGFloat { (CGFloat(i) + 0.5) * w }
            if !chico {
                for (i, n) in ["Bajo", "Medio", "Alto"].enumerated() {
                    let r = CGRect(x: 0, y: y(Double(i + 1)) + 1, width: ancho, height: y(Double(i)) - y(Double(i + 1)) - 2)
                    g.fill(Path(roundedRect: r, cornerRadius: 6), with: .color(.estres(Double(i) + 0.5).opacity(0.09)))
                    g.draw(Text(n).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width, y: r.midY), anchor: .trailing)
                }
            }
            // Tramos seguidos con lectura.
            var tramos: [[CGPoint]] = [], u: [CGPoint] = []
            for i in q.indices {
                if q[i].valor != nil {
                    let c = (max(0, i - 1)...min(q.count - 1, i + 1)).compactMap { q[$0].valor }
                    u.append(CGPoint(x: x(i), y: y((c.reduce(0, +) / Double(c.count) + q[i].valor!) / 2)))
                } else if !u.isEmpty { tramos.append(u); u = [] }
            }
            if !u.isEmpty { tramos.append(u) }
            let color = GraphicsContext.Shading.linearGradient(Gradient(stops: [.init(color: .ten, location: 0), .init(color: .ten, location: 0.28), .init(color: .ojo, location: 0.5), .init(color: .mal, location: 0.78), .init(color: .mal, location: 1)]),
                                                               startPoint: CGPoint(x: 0, y: base), endPoint: CGPoint(x: 0, y: arriba))
            for (a, b) in zip(tramos, tramos.dropFirst()) {
                var l = Path(); l.move(to: a.last!); l.addLine(to: b[0])
                g.stroke(l, with: .color(.sub.opacity(0.6)), style: StrokeStyle(lineWidth: chico ? 1.4 : 1.8, lineCap: .round, dash: [0.5, chico ? 4 : 6]))
            }
            for t in tramos {
                if t.count == 1 { g.fill(Path(ellipseIn: CGRect(x: t[0].x - grueso * 0.7, y: t[0].y - grueso * 0.7, width: grueso * 1.4, height: grueso * 1.4)), with: color); continue }
                var l = Path(); l.move(to: t[0])
                for i in 1..<t.count {
                    let m = (t[i - 1].x + t[i].x) / 2
                    l.addCurve(to: t[i], control1: CGPoint(x: m, y: t[i - 1].y), control2: CGPoint(x: m, y: t[i].y))
                }
                g.stroke(l, with: color, style: StrokeStyle(lineWidth: grueso, lineCap: .round, lineJoin: .round))
            }
            if let f = tramos.last?.last {
                let r: CGFloat = chico ? 4 : 6
                g.fill(Path(ellipseIn: CGRect(x: f.x - r - 2, y: f.y - r - 2, width: 2 * r + 4, height: 2 * r + 4)), with: .color(.tarjeta))
                g.fill(Path(ellipseIn: CGRect(x: f.x - r, y: f.y - r, width: 2 * r, height: 2 * r)), with: color)
            }
            // Franja de abajo: cuándo te moviste.
            let fy = base + (chico ? 7 : 9), fh: CGFloat = chico ? 4 : 6
            g.fill(Path(roundedRect: CGRect(x: 0, y: fy, width: ancho, height: fh), cornerRadius: fh / 2), with: .color(.pista.opacity(0.6)))
            var i = 0
            while i < q.count {
                var j = i
                while j + 1 < q.count, q[j + 1].tipo == q[i].tipo { j += 1 }
                if q[i].tipo == .movimiento { g.fill(Path(roundedRect: CGRect(x: CGFloat(i) * w, y: fy, width: max(fh, CGFloat(j - i + 1) * w), height: fh), cornerRadius: fh / 2), with: .color(.esf)) }
                i = j + 1
            }
            if !chico {
                let cada = q.count > 56 ? 16 : q.count > 28 ? 12 : 4
                for k in stride(from: 0, to: max(0, q.count - 3), by: cada) {
                    g.draw(Text(F.hora(q[k].t)).font(.caption).foregroundColor(.sub), at: CGPoint(x: CGFloat(k) * w, y: s.height - 8), anchor: .leading)
                }
            }
        }
        .accessibilityLabel("Estrés del día, de 0 a 3, cada 15 minutos")
    }
}
