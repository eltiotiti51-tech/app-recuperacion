import SwiftUI

/// Cada dato se puede ver en su forma original o como círculo.
enum Vista: String, CaseIterable, Hashable { case linea, circulo }

enum Parte: String, CaseIterable, Identifiable {
    case recuperacion, sueno, esfuerzo, estres, edad
    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .recuperacion: return "Recuperación"
        case .sueno: return "Sueño"
        case .esfuerzo: return "Esfuerzo"
        case .estres: return "Estrés"
        case .edad: return "Edad corporal"
        }
    }
    var color: Color {
        switch self {
        case .recuperacion: return .rec
        case .sueno: return .sue
        case .esfuerzo: return .esf
        case .estres: return .ten
        case .edad: return .edad
        }
    }
    var icono: String {
        switch self {
        case .recuperacion: return "heart.fill"
        case .sueno: return "moon.fill"
        case .esfuerzo: return "bolt.fill"
        case .estres: return "waveform.path"
        case .edad: return "person.fill"
        }
    }
    /// Donde se guarda la forma elegida.
    var clave: String {
        switch self {
        case .recuperacion: return "vistaRecuperacion"
        case .sueno: return "vistaSueno"
        case .esfuerzo: return "vistaEsfuerzo"
        case .estres: return "vistaEstres"
        case .edad: return "vistaEdad"
        }
    }
    /// Todo parte como en el diseño original, salvo el estrés.
    var inicial: Vista { self == .estres ? .circulo : .linea }

    func nombre(_ v: Vista) -> String {
        self == .estres ? (v == .linea ? "Barras" : "Velocímetro") : (v == .linea ? "Línea" : "Círculo")
    }
}

extension Color {
    private static let logoOscuro: [UInt32] = [0x27E6B6, 0x44E1D0, 0x61C2E2, 0x79A9EB, 0x957EF2, 0x8F58F1]
    private static let logoClaro: [UInt32] = [0x0A9C78, 0x0C8F8C, 0x1F86B0, 0x3F6FCB, 0x6A55D6, 0x6E3BD8]

    /// Colores del logo, del verde (0) al morado (1).
    static func logo(_ f: Double) -> Color {
        func mezcla(_ q: [UInt32]) -> UInt32 {
            let x = f.entre(0, 1) * Double(q.count - 1), i = min(q.count - 2, Int(x)), t = x - Double(i)
            var r: UInt32 = 0
            for s in [UInt32(16), 8, 0] {
                let a = Double(q[i] >> s & 255), b = Double(q[i + 1] >> s & 255)
                r |= UInt32((a + (b - a) * t).rounded()) << s
            }
            return r
        }
        return Color(claro: mezcla(logoClaro), oscuro: mezcla(logoOscuro))
    }
}

/// Anillo de líneas cortas que se encienden hasta el valor.
struct Rayas: View, Animatable {
    var lleno: Double
    let banda: ClosedRange<Double>?
    let marca: Double?
    let colorMarca: Color
    let giro: Double
    let tenue: Double?
    let color: (Double) -> Color
    var animatableData: Double { get { lleno } set { lleno = newValue } }

    var body: some View {
        Canvas { g, s in
            let r = s.width / 2, largo = s.width * 0.1, cerrado = giro >= 360
            let n = Int((Double(s.width) * giro / 360 * 0.2).rounded()) + 22
            let grueso = min(4, r * 2 * .pi * CGFloat(giro / 360) / CGFloat(n) * 0.42)
            func raya(_ f: Double, _ fuera: CGFloat, _ dentro: CGFloat) -> Path {
                let a = (cerrado ? -90 : 90 + (360 - giro) / 2) + f * giro, x = CGFloat(cos(a * .pi / 180)), y = CGFloat(sin(a * .pi / 180))
                var p = Path()
                p.move(to: CGPoint(x: r + x * (r - fuera), y: r + y * (r - fuera)))
                p.addLine(to: CGPoint(x: r + x * (r - dentro), y: r + y * (r - dentro)))
                return p
            }
            let borde = largo * 0.45
            let pasos = Double(cerrado ? n : n - 1)
            // La marca ocupa el lugar de una línea, para no cortar a las vecinas.
            let lugar = marca.map { Int(($0.entre(0, 1) * pasos).rounded()) % n }
            for i in 0..<n where i != lugar {
                let f = Double(i) / pasos
                let c: Color
                if lleno > 0, f <= lleno { c = color(f) } else if let b = banda, b.contains(f) { c = color(f).opacity(0.42) } else if let t = tenue { c = color(f).opacity(t) } else { c = .pista }
                g.stroke(raya(f, borde, borde + largo), with: .color(c), style: StrokeStyle(lineWidth: grueso, lineCap: .round))
            }
            if let m = lugar {
                g.stroke(raya(Double(m) / pasos, borde * 0.4, borde * 1.6 + largo), with: .color(colorMarca), style: StrokeStyle(lineWidth: grueso * 1.35, lineCap: .round))
            }
        }
    }
}

struct Aro<C: View>: View {
    private let f: Double, lado: CGFloat, banda: ClosedRange<Double>?, marca: Double?, colorMarca: Color, giro: Double, tenue: Double?, sigue: Bool
    private let color: (Double) -> Color
    private let centro: C
    @Environment(\.accessibilityReduceMotion) private var quieto
    @State private var lleno: Double

    /// `sigue`: la marca acompaña al valor, como la aguja de un velocímetro.
    init(_ f: Double?, lado: CGFloat, banda: ClosedRange<Double>? = nil, marca: Double? = nil, colorMarca: Color = .coach, giro: Double = 360, tenue: Double? = nil, sigue: Bool = false,
         color: @escaping (Double) -> Color, @ViewBuilder centro: () -> C) {
        self.f = (f ?? 0).entre(0, 1)
        self.lado = lado
        self.banda = banda
        self.marca = marca
        self.colorMarca = colorMarca
        self.giro = giro
        self.tenue = tenue
        self.sigue = sigue && f != nil
        self.color = color
        self.centro = centro()
        _lleno = State(initialValue: 0)
    }

    /// Un arco abierto no ocupa la parte de abajo.
    private var alto: CGFloat { giro >= 360 ? lado : lado * CGFloat(0.5 + 0.5 * cos((360 - giro) / 2 * .pi / 180)) + 4 }

    var body: some View {
        ZStack(alignment: .top) {
            Rayas(lleno: lleno, banda: banda, marca: sigue ? lleno : marca, colorMarca: colorMarca, giro: giro, tenue: tenue, color: color)
                .frame(width: lado, height: lado).accessibilityHidden(true)
            centro.frame(width: lado * 0.68, height: lado)
        }
        .frame(width: lado, height: alto, alignment: .top)
        .onAppear { withAnimation(quieto ? nil : .easeOut(duration: 0.8)) { lleno = f } }
        .onChange(of: f) { v in withAnimation(quieto ? nil : .easeOut(duration: 0.5)) { lleno = v } }
        .accessibilityElement(children: .combine)
    }
}

/// Número y palabra para el centro del círculo.
struct Centro: View {
    let v: String
    let u: String
    let palabra: String
    let t: CGFloat
    let c: Color
    init(_ v: String, _ u: String, _ palabra: String, t: CGFloat, c: Color = .sub) { (self.v, self.u, self.palabra, self.t, self.c) = (v, u, palabra, t, c) }
    var body: some View {
        VStack(spacing: t > 40 ? 2 : 0) {
            Numero(v, u, t)
            if !palabra.isEmpty { Text(palabra).font(.system(size: max(12, t * 0.34), weight: .semibold)).foregroundColor(c).lineLimit(1).minimumScaleFactor(0.7) }
        }
    }
}

/// Explica qué significa una marca del círculo.
struct Leyenda: View {
    let t: String
    let c: Color
    init(_ t: String, _ c: Color) { (self.t, self.c) = (t, c) }
    var body: some View {
        HStack(spacing: 7) { Capsule().fill(c).frame(width: 3.5, height: 15); Text(t).nota() }.accessibilityElement(children: .combine)
    }
}

/// Estrés de 0 a 3, con los colores del logo.
struct Velocimetro: View {
    let v: Double?
    let lado: CGFloat
    var body: some View {
        let grande = lado > 160
        VStack(spacing: grande ? 0 : -2) {
            Aro(v.map { $0 / 3 }, lado: lado, colorMarca: .primary, giro: 230, tenue: 0.45, sigue: true, color: { Color.logo($0) }) {
                Centro(v.map { F.n($0, 1) } ?? "--", "", v.map { Textos.nivel(estres: $0) } ?? "", t: lado * 0.27, c: v.map { Color.logo($0 / 3) } ?? .sub)
            }
            if grande {
                HStack { Text("0"); Spacer(); Text("3") }.font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundColor(.sub).frame(width: lado * 0.84).accessibilityHidden(true)
            }
        }
    }
}

/// Siete columnas con la letra del día.
struct Semana: View {
    var dias: [ResumenDia], alto: CGFloat, v: (ResumenDia) -> (Double, Color)?
    var body: some View {
        HStack(alignment: .bottom, spacing: 9) {
            ForEach(dias) { d in
                let u = d.dia == dias.last?.dia
                VStack(spacing: 5) {
                    if let (f, c) = v(d) { Capsule().fill(c).opacity(u ? 1 : 0.42).frame(width: 12, height: max(12, alto * f)) }
                    else { Capsule().fill(Color.pista).frame(width: 12, height: 12) }
                    Text(F.letra(d.dia)).font(.caption.weight(.semibold)).foregroundColor(u ? .primary : .sub)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: alto + 22, alignment: .bottom).accessibilityHidden(true)
    }
}

/// Lo dormido contra lo que hacía falta. El largo completo es la meta; si se durmió de más, una marca la muestra.
struct BarraSueno: View {
    var n: Noche, alto: CGFloat = 26, meta = ""
    var body: some View {
        let sobra = n.minutos > n.necesidad + 15, tope = max(1, sobra ? n.minutos : n.necesidad), r = min(9, alto * 0.36)
        VStack(spacing: 5) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color.pista)
                    RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color.sue).frame(width: max(alto * 0.5, g.size.width * min(1, n.minutos / tope)))
                }
                .frame(height: alto)
                .overlay(alignment: .leading) {
                    if sobra { Capsule().fill(Color.primary).frame(width: 3, height: alto + 6).offset(x: g.size.width * n.necesidad / tope - 1.5) }
                }
            }
            .frame(height: alto)
            HStack {
                Text("0 h")
                Spacer()
                Text(sobra ? F.duracion(n.minutos) : meta + F.duracion(n.necesidad))
            }
            .font(.caption).foregroundColor(.sub).lineLimit(1)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Dormiste \(F.duracion(n.minutos)) de \(F.duracion(n.necesidad))")
    }
}

/// La noche de un vistazo: tramos dormido y ratos despierto.
struct Tira: View {
    var n: Noche
    var body: some View {
        Canvas { g, s in
            let total = max(1, n.b - n.a)
            var cortes: [(Double, Double, Bool)] = [], t = n.a
            for h in n.despierto { cortes.append((t, h.a, false)); cortes.append((h.a, h.b, true)); t = h.b }
            cortes.append((t, n.b, false))
            for (a, b, d) in cortes where b > a {
                let x = CGFloat((a - n.a) / total) * s.width, w = CGFloat((b - a) / total) * s.width
                g.fill(Path(roundedRect: CGRect(x: x + 1, y: 0, width: max(2, w - 2), height: s.height), cornerRadius: min(8, w / 2.2)), with: .color(d ? .mal : .sue))
            }
            for r in n.inquietos ?? [] where !n.despierto.contains(where: { r.a <= $0.b + 300 && r.b >= $0.a - 300 }) {
                let c = CGFloat(((r.a + r.b) / 2 - n.a) / total) * s.width, w = max(5, CGFloat((r.b - r.a) / total) * s.width)
                g.fill(Path(roundedRect: CGRect(x: c - w / 2, y: 0, width: w, height: s.height), cornerRadius: 2.5), with: .color(.inquieto))
            }
        }
        .accessibilityHidden(true)
    }
}

struct EstresMini: View {
    var p: [PuntoEstres]
    var body: some View {
        // Una columna por hora, con el mínimo y el máximo.
        let horas = Dictionary(grouping: p) { Cal.c.component(.hour, from: Date(timeIntervalSince1970: $0.t)) }
        let desde = min(14, p.prefix(64).last { $0.tipo == .durmiendo }.map { Cal.c.component(.hour, from: Date(timeIntervalSince1970: $0.t)) }
            ?? horas.filter { $0.value.contains { $0.tipo != .sinReloj } }.keys.min() ?? 9)
        Canvas { g, s in
            let n = 24 - desde, w = s.width / CGFloat(n), base = s.height - 16
            for h in desde..<24 {
                let x = CGFloat(h - desde) * w, q = horas[h] ?? [], v = q.compactMap(\.valor)
                func y(_ e: Double) -> CGFloat { base - CGFloat(e / 3) * base }
                if let a = v.min(), let b = v.max() {
                    let alto = max(9, y(a) - y(b))
                    g.fill(Path(roundedRect: CGRect(x: x + w * 0.2, y: max(0, min(base - alto, (y(a) + y(b)) / 2 - alto / 2)), width: w * 0.6, height: alto), cornerRadius: w * 0.3), with: .color(.ten))
                } else if q.contains(where: { $0.tipo == .movimiento }) {
                    g.fill(Path(roundedRect: CGRect(x: x + w * 0.2, y: base * 0.35, width: w * 0.6, height: base * 0.45), cornerRadius: w * 0.3), with: .color(.esf.opacity(0.42)))
                } else {
                    g.fill(Path(ellipseIn: CGRect(x: x + w / 2 - 1.2, y: base - 4, width: 2.4, height: 2.4)), with: .color(.pista))
                }
                if (h - desde) % 4 == 0 { g.draw(Text("\(h)").font(.caption2).foregroundColor(.sub), at: CGPoint(x: x + w / 2, y: s.height - 6)) }
            }
        }
        .accessibilityHidden(true)
    }
}
