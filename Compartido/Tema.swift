import SwiftUI

extension Color {
    private static func hex(_ x: UInt32) -> UIColor {
        UIColor(red: CGFloat(x >> 16 & 255) / 255, green: CGFloat(x >> 8 & 255) / 255, blue: CGFloat(x & 255) / 255, alpha: 1)
    }
    init(claro: UInt32, oscuro: UInt32) { self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? Color.hex(oscuro) : Color.hex(claro) }) }

    static let fondo = Color(claro: 0xF2F2F7, oscuro: 0x000000)
    static let tarjeta = Color(claro: 0xFFFFFF, oscuro: 0x1C1C1E)
    static let sub = Color(claro: 0x66666C, oscuro: 0xA1A1A8)
    static let linea = Color(claro: 0xE2E2E7, oscuro: 0x38383B)
    static let pista = Color(claro: 0xE3E3E8, oscuro: 0x37373A)
    static let rec = Color(claro: 0x1A7F37, oscuro: 0x30D158)
    static let sue = Color(claro: 0x5552D9, oscuro: 0x8E8BFF)
    static let inquieto = Color(claro: 0xC9C7FF, oscuro: 0xE6E5FF)
    static let esf = Color(claro: 0xB45300, oscuro: 0xFF9F0A)
    static let ten = Color(claro: 0x0B7285, oscuro: 0x40C8E0)
    static let coach = Color(claro: 0x0066D6, oscuro: 0x409CFF)
    static let edad = Color(claro: 0xD11F4E, oscuro: 0xFF6482)
    static let ojo = Color(claro: 0xA86F00, oscuro: 0xFFD60A)
    static let mal = Color(claro: 0xD12C24, oscuro: 0xFF6961)
    static let sobre = Color(claro: 0xFFFFFF, oscuro: 0x000000)
    static let segmento = Color(claro: 0xFFFFFF, oscuro: 0x636366)

    static func recuperacion(_ r: Double) -> Color { r >= 67 ? .rec : r >= 34 ? .ojo : .mal }
}

/// Número redondeado con su unidad más chica.
struct Numero: View {
    var v: String, u = "", t: CGFloat = 26, c: Color = .primary
    init(_ v: String, _ u: String = "", _ t: CGFloat = 26, _ c: Color = .primary) { (self.v, self.u, self.t, self.c) = (v, u, t, c) }
    var body: some View {
        (Text(v).font(.system(size: t, weight: .semibold, design: .rounded)).foregroundColor(c)
            + Text(u.isEmpty ? "" : " " + u).font(.system(size: max(14, t * 0.44), weight: .semibold, design: .rounded)).foregroundColor(.sub))
            .lineLimit(1).minimumScaleFactor(0.6)
    }
}

/// "7 h 24 min" con las unidades chicas.
struct Tiempo: View {
    var m: Double, t: CGFloat = 32
    var body: some View {
        let x = Int(m.rounded())
        HStack(spacing: 6) {
            if x >= 60 { Numero("\(x / 60)", "h", t) }
            if x < 60 || x % 60 > 0 { Numero("\(x % 60)", "min", t) }
        }
    }
}

extension View {
    func tarjeta(_ espacio: CGFloat = 16) -> some View {
        padding(espacio).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.tarjeta, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
    func lista() -> some View {
        padding(.horizontal, 16).padding(.vertical, 2).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.tarjeta, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
    func nota() -> some View { font(.footnote).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true) }
}

struct Raya: View { var body: some View { Rectangle().fill(Color.linea).frame(height: 0.5) } }

struct Titulo: View {
    var t: String
    init(_ t: String) { self.t = t }
    var body: some View { Text(t).font(.title2.bold()).padding(.top, 12).padding(.horizontal, 4).accessibilityAddTraits(.isHeader) }
}

struct Cabecera: View {
    var icono: String, t: String, c: Color, extra = "", flecha = true
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icono).imageScale(.medium)
            Text(t)
            Spacer(minLength: 4)
            if !extra.isEmpty { Text(extra).font(.subheadline).foregroundColor(.sub) }
            if flecha { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.sub) }
        }
        .font(.subheadline.weight(.semibold)).foregroundColor(c)
    }
}

/// Regla con la posición de hoy y la franja habitual.
struct Regla: View {
    var pos: Double, c: Color, bajo: Double?, alto: Double?, marcas = 55, h: CGFloat = 26
    var body: some View {
        Canvas { g, s in
            for i in 0..<marcas {
                let f = Double(i) / Double(marcas - 1) * 100, x = 2 + CGFloat(i) * (s.width - 4) / CGFloat(marcas - 1)
                let en = bajo.map { f >= $0 } ?? false && alto.map { f <= $0 } ?? false
                let y: CGFloat = en ? 6 : 4
                var p = Path(); p.move(to: CGPoint(x: x, y: s.height / 2 - y)); p.addLine(to: CGPoint(x: x, y: s.height / 2 + y))
                g.stroke(p, with: .color(en ? c.opacity(0.42) : .pista), style: StrokeStyle(lineWidth: min(2.6, s.width / CGFloat(marcas) * 0.5), lineCap: .round))
            }
            let x = 3 + CGFloat(pos.entre(0, 100)) / 100 * (s.width - 6)
            g.fill(Path(CGRect(x: x - 4.5, y: 0, width: 9, height: s.height)), with: .color(.tarjeta))
            g.fill(Path(roundedRect: CGRect(x: x - 2.5, y: 1, width: 5, height: s.height - 2), cornerRadius: 2.5), with: .color(c))
        }
        .frame(height: h).accessibilityHidden(true)
    }
}

struct Linea: View {
    var v: [Double], c: Color
    var body: some View {
        Canvas { g, s in
            guard v.count > 1, let a = v.min(), let b = v.max() else { return }
            func p(_ i: Int) -> CGPoint {
                CGPoint(x: 5 + CGFloat(i) * (s.width - 10) / CGFloat(v.count - 1), y: s.height - 6 - CGFloat((v[i] - a) / max(b - a, 1e-6)) * (s.height - 12))
            }
            var l = Path(); l.addLines(v.indices.map(p))
            g.stroke(l, with: .color(c), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            let u = p(v.count - 1)
            g.fill(Path(ellipseIn: CGRect(x: u.x - 6, y: u.y - 6, width: 12, height: 12)), with: .color(.tarjeta))
            g.fill(Path(ellipseIn: CGRect(x: u.x - 4, y: u.y - 4, width: 8, height: 8)), with: .color(c))
        }
        .accessibilityHidden(true)
    }
}

struct Barra: View {
    var f: Double, c: Color, h: CGFloat = 7
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color.pista).overlay(alignment: .leading) { Capsule().fill(c).frame(width: max(f > 0 ? h : 0, g.size.width * f.entre(0, 1))) }
        }
        .frame(height: h).accessibilityHidden(true)
    }
}

struct Fila: View {
    var n: String, v: String, u = "", d = "", ultima = false
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(n).font(.callout.weight(.semibold))
                    if !d.isEmpty { Text(d).nota() }
                }
                Spacer(minLength: 4)
                Numero(v, u, 21)
            }
            .padding(.vertical, 13)
            if !ultima { Raya() }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Número grande con su palabra al lado.
struct Portada: View {
    var v: String, u: String, palabra: String, c: Color
    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            Numero(v, u, 72, c)
            Spacer()
            Text(palabra).font(.title3.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }
}

/// Solo para fotografiar la parte de abajo de cada pantalla en las pruebas.
let corrido: CGFloat = {
    let a = ProcessInfo.processInfo.arguments
    return a.firstIndex(of: "-corrido").flatMap { $0 + 1 < a.count ? Double(a[$0 + 1]) : nil }.map { CGFloat($0) } ?? 0
}()

/// Cuando todavía no hay con qué calcular.
struct Vacio: View {
    var icono: String, t: String, d: String, c: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icono).font(.title2).foregroundColor(c)
            Text(t).font(.headline)
            Text(d).font(.subheadline).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true)
        }
        .tarjeta()
    }
}

struct Calibrando: View {
    var dias: Int
    var body: some View {
        Label("Calibrando: \(dias) de \(Motor.diasCalibrar) noches. Mientras tanto el puntaje es provisorio y se queda más cerca del centro.", systemImage: "gauge.medium")
            .font(.footnote).foregroundColor(.sub)
    }
}

struct Pantalla<C: View>: View {
    var t: String, sub = ""
    @ViewBuilder var contenido: C
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if !sub.isEmpty { Text(sub).font(.subheadline).foregroundColor(.sub) }
                contenido
            }
            .padding(.horizontal, 16).padding(.bottom, 32).padding(.top, -corrido)
        }
        .background(Color.fondo.ignoresSafeArea())
        .navigationTitle(t)
    }
}

struct BotonAncho: ButtonStyle {
    var c: Color, lleno = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth: .infinity, minHeight: 50)
            .foregroundColor(lleno ? .sobre : c).background(lleno ? c : .pista, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
