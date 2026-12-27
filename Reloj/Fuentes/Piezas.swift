import SwiftUI
import WatchKit

/// Todo se dibujó para 42 mm; en 38 mm se achica en proporción.
let escala: CGFloat = min(1, max(0.8, (Demo.chico ? 136 : WKInterfaceDevice.current().screenBounds.width) / 156))
func z(_ x: CGFloat) -> CGFloat { x * escala }

/// En las capturas de prueba, encierra la pantalla en lo que mide un reloj de 38 mm.
extension View {
    @ViewBuilder func enChico() -> some View {
        if Demo.chico { frame(width: 136, height: 150).clipped().overlay(Rectangle().stroke(Color.gris.opacity(0.7), lineWidth: 0.5)) } else { self }
    }
}

extension Color {
    static let rosa = Color(red: 1, green: 0.392, blue: 0.51)
    static let verde = Color(red: 0.188, green: 0.82, blue: 0.345)
    static let morado = Color(red: 0.557, green: 0.545, blue: 1)
    static let ambar = Color(red: 1, green: 0.702, blue: 0.251)
    static let cafe = Color(red: 1, green: 0.541, blue: 0.239)
    static let gris = Color(white: 0.62)
    static let tarjeta = Color(white: 0.115)
}

struct Icono: View {
    let n: String, lado: CGFloat
    var body: some View { Image(n).resizable().renderingMode(.template).scaledToFit().frame(width: z(lado), height: z(lado)) }
}

/// Anillo grueso, como los de Actividad.
struct Anillo<C: View>: View {
    var f: Double, c: Color, grueso: CGFloat = 13
    @ViewBuilder var centro: C
    var body: some View {
        let ancho = z(grueso)
        return cuerpo(ancho)
    }

    private func cuerpo(_ ancho: CGFloat) -> some View {
        GeometryReader { g in
            let d = min(g.size.width, g.size.height)
            ZStack {
                Circle().stroke(c.opacity(0.2), lineWidth: ancho)
                Circle().trim(from: 0, to: min(1, max(0.001, f))).stroke(c, style: StrokeStyle(lineWidth: ancho, lineCap: .round)).rotationEffect(.degrees(-90))
                // El texto nunca pisa el anillo.
                centro.frame(width: max(20, (d - ancho) * 0.76))
            }
            .frame(width: d, height: d).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(ancho / 2)
    }
}

/// Sesenta marcas que se van encendiendo.
struct Marcas: View {
    var f: Double, c: Color
    var body: some View {
        Canvas { g, s in
            let r = min(s.width, s.height) / 2 - 2, m = CGPoint(x: s.width / 2, y: s.height / 2)
            for i in 0..<60 {
                let a = Double(i) / 60 * 2 * .pi - .pi / 2
                var p = Path()
                p.move(to: CGPoint(x: m.x + cos(a) * (r - 13), y: m.y + sin(a) * (r - 13)))
                p.addLine(to: CGPoint(x: m.x + cos(a) * r, y: m.y + sin(a) * r))
                g.stroke(p, with: .color(c.opacity(Double(i) / 60 < f ? 1 : 0.2)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
            }
        }
        .animation(.linear(duration: 0.5), value: f)
    }
}

/// Un número grande con una línea debajo.
struct Cifra: View {
    var v: String, d: String = "", t: CGFloat = 44, c: Color = .gris
    var body: some View {
        VStack(spacing: 0) {
            Text(v).font(.system(size: z(t), weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            if !d.isEmpty { Text(d).font(.system(size: z(13), weight: .medium)).foregroundColor(c).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, z(6)) }
        }
    }
}

struct Par: View {
    var a: (String, String), b: (String, String)
    var body: some View {
        HStack {
            ForEach([0, 1], id: \.self) { i in
                let x = i == 0 ? a : b
                VStack(spacing: 0) { Text(x.0).font(.system(size: z(13))).foregroundColor(.gris); Text(x.1).font(.system(size: z(18), weight: .semibold)).monospacedDigit() }.frame(maxWidth: .infinity)
            }
        }
    }
}

struct Boton: ButtonStyle {
    var c: Color
    func makeBody(configuration q: Configuration) -> some View {
        q.label.font(.system(size: z(17), weight: .semibold)).foregroundColor(.black).frame(maxWidth: .infinity).frame(height: z(40))
            .background(c.opacity(q.isPressed ? 0.7 : 1), in: Capsule())
    }
}

/// Instrucciones antes de partir.
struct Antes: View {
    var icono: String, c: Color, texto: String, boton = "Empezar", error: String?
    let partir: () -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: z(7)) {
                Icono(n: icono, lado: 26).foregroundColor(c)
                Text(error ?? texto).font(.system(size: z(15))).foregroundColor(error == nil ? .white : .ambar).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button(boton, action: partir).buttonStyle(Boton(c: c))
            }
            .padding(.horizontal, 4)
        }
    }
}

/// Cómo quedó contra lo propio.
struct Contra {
    var texto: String, c: Color
    /// `mejorBajo`: si conviene que el número sea más bajo.
    init(_ id: String, _ v: Double, unidad: String, mejorBajo: Bool, margen: Double) {
        guard let h = Historial.habitual(id) else {
            let n = Historial.faltan(id)
            (texto, c) = (n > 1 ? "Faltan \(n) días para comparar" : "Falta 1 día para comparar", .gris)
            return
        }
        let d = v - h
        if abs(d) < margen { (texto, c) = ("Como siempre", .verde); return }
        (texto, c) = ("\(Int(abs(d).rounded())) \(unidad) \(d < 0 ? "bajo" : "sobre") lo tuyo", (d < 0) == mejorBajo ? .verde : .ambar)
    }
}

func reloj(_ s: Double) -> String { let n = max(0, Int(s.rounded(.up))); return String(format: "%d:%02d", n / 60, n % 60) }
