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

// MARK: Elegir

/// Menú que aparece al mantener presionada una tarjeta.
struct MenuVista: View {
    let p: Parte
    @Binding var v: Vista
    var body: some View {
        Picker(p.nombre, selection: $v) {
            ForEach(Vista.allCases, id: \.self) { x in
                Label(p.nombre(x), systemImage: x == .linea ? (p == .estres ? "chart.bar.fill" : "ruler") : (p == .estres ? "gauge.medium" : "circle.dashed")).tag(x)
            }
        }
    }
}

struct VistasView: View {
    @AppStorage("vistaRecuperacion") private var recuperacion = Parte.recuperacion.inicial
    @AppStorage("vistaSueno") private var sueno = Parte.sueno.inicial
    @AppStorage("vistaEsfuerzo") private var esfuerzo = Parte.esfuerzo.inicial
    @AppStorage("vistaEstres") private var estres = Parte.estres.inicial
    @AppStorage("vistaEdad") private var edad = Parte.edad.inicial

    var body: some View {
        Form {
            Section {
                ForEach(Parte.allCases) { p in fila(p, valor(p)) }
            } footer: { Text("También puedes mantener presionada una tarjeta del Resumen para cambiarla.") }
            Section {
                Button("Ver todo en círculo") { for p in Parte.allCases { valor(p).wrappedValue = .circulo } }
                Button("Volver al diseño original") { for p in Parte.allCases { valor(p).wrappedValue = p.inicial } }
            }
        }
        .navigationTitle("Cómo se ven tus datos").navigationBarTitleDisplayMode(.inline)
    }

    private func valor(_ p: Parte) -> Binding<Vista> {
        switch p {
        case .recuperacion: return $recuperacion
        case .sueno: return $sueno
        case .esfuerzo: return $esfuerzo
        case .estres: return $estres
        case .edad: return $edad
        }
    }

    private func fila(_ p: Parte, _ v: Binding<Vista>) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(p.nombre).font(.callout.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 22)
            ForEach(Vista.allCases, id: \.self) { x in
                let si = v.wrappedValue == x
                Button { v.wrappedValue = x } label: {
                    VStack(spacing: 6) {
                        Miniatura(p: p, v: x).frame(width: 88, height: 62)
                            .background(Color.fondo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(si ? Color.coach : Color.linea, lineWidth: si ? 2.5 : 1))
                        Text(p.nombre(x)).font(.footnote).lineLimit(1).minimumScaleFactor(0.8)
                        Image(systemName: si ? "checkmark.circle.fill" : "circle").font(.title3).foregroundColor(si ? .coach : .sub)
                    }
                    .frame(width: 88).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore).accessibilityLabel("\(p.nombre), \(p.nombre(x))").accessibilityAddTraits(si ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.vertical, 6)
    }
}

/// Dibujo chico de cada forma, para elegir mirando.
struct Miniatura: View {
    let p: Parte
    let v: Vista
    var body: some View {
        if v == .circulo {
            if p == .estres {
                Aro(0.45, lado: 52, colorMarca: .primary, giro: 230, tenue: 0.45, sigue: true, color: { Color.logo($0) }) { EmptyView() }
            } else {
                Aro(p == .esfuerzo ? 0.55 : p == .edad ? 0.4 : 0.76, lado: 50, marca: p == .edad ? 0.6 : p == .esfuerzo ? nil : 0.6, colorMarca: p == .edad ? .primary : .coach, giro: p == .edad ? 250 : 360, color: { _ in p.color }) { EmptyView() }
            }
        } else {
            switch p {
            case .recuperacion, .esfuerzo:
                Regla(pos: p == .esfuerzo ? 55 : 76, c: p.color, bajo: 50, alto: 88, marcas: 17, h: 24).padding(.horizontal, 12)
            case .sueno:
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(p.color).frame(height: 20).padding(.horizontal, 12)
            case .estres:
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(Array([12, 18, 9, 26, 34, 22, 14].enumerated()), id: \.offset) { _, h in Capsule().fill(p.color).frame(width: 5, height: CGFloat(h)) }
                }
            case .edad:
                Capsule().fill(Color.pista).frame(height: 7).overlay(Circle().fill(p.color).frame(width: 15, height: 15).offset(x: -8)).padding(.horizontal, 12)
            }
        }
    }
}
