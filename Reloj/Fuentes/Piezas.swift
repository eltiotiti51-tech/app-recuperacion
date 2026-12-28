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
    static let amarillo = Color(red: 1, green: 0.84, blue: 0.04)
    static let celeste = Color(red: 0.25, green: 0.78, blue: 0.88)
    static let azul = Color(red: 0.25, green: 0.61, blue: 1)
    static let gris = Color(white: 0.62)
    static let tarjeta = Color(white: 0.115)
}

struct Icono: View {
    let n: String, lado: CGFloat
    var body: some View { Image(n).resizable().renderingMode(.template).scaledToFit().frame(width: z(lado), height: z(lado)) }
}

/// El círculo de rayitas de Zenit: sesenta marcas que se van encendiendo.
struct Anillo<C: View>: View {
    var f: Double, c: Color, icono: String? = nil
    @ViewBuilder var centro: C
    var body: some View {
        GeometryReader { g in
            let d = min(g.size.width, g.size.height), largo = d * 0.095
            ZStack {
                Canvas { q, s in
                    let r = d / 2 - 2, m = CGPoint(x: s.width / 2, y: s.height / 2)
                    for i in 0..<60 {
                        let a = Double(i) / 60 * 2 * .pi - .pi / 2
                        var p = Path()
                        p.move(to: CGPoint(x: m.x + cos(a) * (r - largo), y: m.y + sin(a) * (r - largo)))
                        p.addLine(to: CGPoint(x: m.x + cos(a) * r, y: m.y + sin(a) * r))
                        q.stroke(p, with: .color(Double(i) / 60 < f ? c : Color(white: 0.22)), style: StrokeStyle(lineWidth: max(2, d * 0.026), lineCap: .round))
                    }
                }
                // El texto nunca pisa las rayitas: en un círculo chico se achica y se va el ícono.
                VStack(spacing: 1) {
                    if let icono, d > z(128) { Icono(n: icono, lado: 15).foregroundColor(c) }
                    centro
                }
                .frame(width: max(20, (d - 2 * largo) * 0.8) / min(1, d / z(98)))
                .scaleEffect(min(1, d / z(98)))
            }
            .frame(width: d, height: d).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

extension View {
    func tarjeta(_ radio: CGFloat = 14) -> some View { background(Color.tarjeta, in: RoundedRectangle(cornerRadius: z(radio), style: .continuous)) }
}

/// Una línea de menú: ícono de color, nombre y el último dato.
struct Fila: View {
    var icono: String, c: Color, t: String, d = "", activa = true
    var body: some View {
        HStack(spacing: z(8)) {
            Icono(n: icono, lado: 19).foregroundColor(activa ? c : .gris).frame(width: z(24))
            Text(t).font(.system(size: z(16), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 2)
            if !d.isEmpty { Text(d).font(.system(size: z(activa ? 14 : 12), weight: .medium)).monospacedDigit().foregroundColor(.gris).lineLimit(1) }
        }
        .padding(.horizontal, z(9)).frame(height: z(38)).tarjeta().opacity(activa ? 1 : 0.5).contentShape(Rectangle())
    }
}

/// Un dato chico en su tarjeta.
struct Dato: View {
    var v: String, d: String, c: Color = .gris
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(v).font(.system(size: z(18), weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(d).font(.system(size: z(12), weight: .medium)).foregroundColor(c).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, z(9)).padding(.vertical, z(4)).frame(maxWidth: .infinity, alignment: .leading).tarjeta(12)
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
struct Contra: View {
    private var texto: String, c: Color, habitual: Double?, unidad: String
    /// `mejorBajo`: si conviene que el número sea más bajo.
    init(_ id: String, _ v: Double, unidad: String, mejorBajo: Bool, margen: Double) {
        self.unidad = unidad
        let h = Demo.fase == nil ? Historial.habitual(id) : Demo.habitual
        habitual = h
        guard let h else {
            let n = Historial.faltan(id)
            (texto, c) = (n > 1 ? "Comparas en \(n) días" : "Comparas mañana", .gris)
            return
        }
        let d = v - h
        if abs(d) < margen { (texto, c) = ("Dentro de lo habitual", .verde); return }
        (texto, c) = ("\(Int(abs(d).rounded())) \(unidad) \(d < 0 ? "bajo" : "sobre") lo tuyo", (d < 0) == mejorBajo ? .verde : .ambar)
    }

    var body: some View {
        if let h = habitual {
            VStack(alignment: .leading, spacing: 0) {
                HStack { Text("Tu normal"); Spacer(); Text("\(Int(h.rounded()))").monospacedDigit() }.font(.system(size: z(14), weight: .semibold))
                Text(texto).font(.system(size: z(13), weight: .medium)).foregroundColor(c).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.horizontal, z(10)).padding(.vertical, z(4)).tarjeta(12)
        } else {
            Text(texto).font(.system(size: z(13), weight: .medium)).foregroundColor(c).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

func reloj(_ s: Double) -> String { let n = max(0, Int(s.rounded(.up))); return String(format: "%d:%02d", n / 60, n % 60) }
