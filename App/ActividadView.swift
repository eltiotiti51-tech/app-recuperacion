import SwiftUI

enum ZonaPulso {
    private static let colores = [Color(claro: 0x0B7285, oscuro: 0x40C8E0), Color(claro: 0x1A7F37, oscuro: 0x30D158), Color(claro: 0xC79200, oscuro: 0xFFD60A),
                                  Color(claro: 0xD96A00, oscuro: 0xFF9F0A), Color(claro: 0xD12C24, oscuro: 0xFF453A)]
    /// De 0 a 4.
    static func color(_ i: Int) -> Color { colores[i] }
}

/// Las cinco zonas en una sola barra.
struct ZonasBarra: View {
    let z: [Double]
    var body: some View {
        GeometryReader { g in
            let q = z.indices.filter { z[$0] >= 1 }, total = max(1, q.reduce(0) { $0 + z[$1] }), libre = g.size.width - CGFloat(max(0, q.count - 1)) * 2
            HStack(spacing: 2) {
                ForEach(q, id: \.self) { i in RoundedRectangle(cornerRadius: 4).fill(ZonaPulso.color(i)).frame(width: max(3, libre * CGFloat(z[i] / total))) }
            }
        }
        .clipped().accessibilityHidden(true)
    }
}

/// Una fila por zona, con sus minutos y sus pulsaciones.
struct ZonasLista: View {
    let z: [Double], maximo: Double
    /// Minutos del entrenamiento que no cayeron en ninguna zona.
    var fuera: Double?

    var body: some View {
        let tope = max(1, z.max() ?? 1, fuera ?? 0)
        VStack(spacing: 13) {
            ForEach((0..<5).reversed(), id: \.self) { i in
                let l = Motor.limites(i + 1, maximo)
                fila("Zona \(i + 1)", ZonaPulso.color(i), z[i], tope, l.alto.map { "\(l.bajo) a \($0)" } ?? "\(l.bajo) o más")
            }
            if let fuera, fuera >= 1 { fila("Fuera", .sub, fuera, tope, "bajo \(Motor.limites(1, maximo).bajo)") }
        }
    }

    private func fila(_ n: String, _ c: Color, _ m: Double, _ tope: Double, _ r: String) -> some View {
        HStack(spacing: 10) {
            Text(n).font(.subheadline.weight(.semibold)).foregroundColor(c).frame(width: 56, alignment: .leading)
            Barra(f: m / tope, c: c)
            Text(F.breve(m)).font(.system(.subheadline, design: .rounded).weight(.semibold)).frame(width: 60, alignment: .trailing)
            Text(r).font(.footnote).foregroundColor(.sub).frame(width: 74, alignment: .trailing)
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .accessibilityElement(children: .combine)
    }
}

struct Icono: View {
    let n: String, c: Color
    var lado: CGFloat = 40
    var body: some View {
        Image(systemName: n).font(.system(size: lado * 0.42, weight: .semibold)).foregroundColor(c)
            .frame(width: lado, height: lado).background(c.opacity(0.16), in: Circle()).accessibilityHidden(true)
    }
}

struct Rejilla<C: View>: View {
    @ViewBuilder var contenido: C
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)], alignment: .leading, spacing: 14) { contenido }
    }
}

struct Dato: View {
    let n: String, v: String, u: String, c: Color
    init(_ n: String, _ v: String, _ u: String = "", _ c: Color = .primary) { (self.n, self.v, self.u, self.c) = (n, v, u, c) }
    var body: some View {
        VStack(alignment: .leading, spacing: 1) { Text(n).font(.subheadline).foregroundColor(.sub); Numero(v, u, 25, c) }.accessibilityElement(children: .combine)
    }
}

extension Actividad {
    var icono: String {
        if fuerza { return "dumbbell.fill" }
        switch nombre {
        case "Bicicleta": return "bicycle"
        case "Carrera": return "figure.run"
        case "Caminata": return "figure.walk"
        case "Senderismo": return "figure.hiking"
        case "Natación": return "figure.pool.swim"
        case "Snowboard": return "figure.snowboarding"
        case "Elíptica": return "figure.elliptical"
        case "Remo": return "figure.rower"
        case "Intervalos": return "figure.highintensity.intervaltraining"
        case "Fútbol": return "figure.soccer"
        case "Yoga": return "figure.yoga"
        default: return "figure.mixed.cardio"
        }
    }
    var color: Color { fuerza ? .esf : .rec }
    var minutos: Double { (b - a) / 60 }
}

struct ListaActividades: View {
    enum Fecha { case hora, semana, corta }
    let q: [Actividad], fecha: Fecha

    var body: some View {
        VStack(spacing: 0) {
            ForEach(q) { a in
                NavigationLink(value: a) {
                    HStack(spacing: 13) {
                        Icono(n: a.icono, c: a.color)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.nombre).font(.callout.weight(.semibold)).foregroundColor(.primary).lineLimit(1)
                            Text("\(cuando(a)) · \(a.km.map { F.n($0, 1) + " km" } ?? F.duracion(a.minutos))").font(.footnote).foregroundColor(.sub).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Numero((a.estimado ? "≈ " : "") + F.n(a.esfuerzo, 1), "", 20, .esf)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.sub)
                    }
                    .padding(.vertical, 11).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine)
                if a.id != q.last?.id { Raya().padding(.leading, 53) }
            }
        }
        .lista()
    }

    private func cuando(_ a: Actividad) -> String {
        let d = Cal.dia(a.a)
        switch fecha {
        case .hora: return F.hora(a.a)
        case .semana: return F.semana[F.diaSemana(d)]
        case .corta: return F.corto(d)
        }
    }
}

/// Todos los entrenamientos, por mes.
struct EntrenamientosView: View {
    @EnvironmentObject var e: Estado
    var body: some View {
        let q = Dictionary(grouping: e.cargas.flatMap(\.actividades)) { Periodo.mes(Cal.dia($0.a)) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(q.keys.sorted(by: >), id: \.self) { m in
                    Titulo(F.rango(m, Cal.sumar(Periodo.mes(m, 1), -1)))
                    ListaActividades(q: q[m]!.sorted { $0.a > $1.a }, fecha: .corta)
                }
                if e.leyendoAntiguos { HStack(spacing: 8) { ProgressView(); Text("Leyendo los más antiguos").nota() } }
                Text("Muestra hasta 2 años, con lo que haya en Salud y Hevy.").nota().padding(.horizontal, 6)
            }
            .padding(.horizontal, 16).padding(.bottom, 32)
        }
        .background(Color.fondo.ignoresSafeArea())
        .navigationTitle("Entrenamientos").navigationBarTitleDisplayMode(.inline)
        .task { await e.cargarAntiguos() }
    }
}

struct ActividadView: View {
    @EnvironmentObject var e: Estado
    let a: Actividad
    @State private var pulso: [Muestra] = []

    var body: some View {
        let d = Cal.dia(a.a), maximo = e.resultado?.pulsoMaximo ?? 190
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Icono(n: a.icono, c: a.color, lado: 58)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(a.nombre).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                        Text("\(F.hora(a.a)) a \(F.hora(a.b))" + (a.origen.map { " · \($0)" } ?? "")).font(.subheadline).foregroundColor(.sub)
                    }
                }
                .padding(.vertical, 6).accessibilityElement(children: .combine)
                Rejilla {
                    Dato("Tiempo", F.reloj(a.b - a.a), "", .ojo)
                    if let k = a.km { Dato("Distancia", F.n(k, 1), "km", .coach) }
                    if let t = a.tonelaje { Dato("Tonelaje", F.miles(t), "kg", .coach) }
                    if let p = a.pulso { Dato("Pulso medio", F.n(p), "lpm", .edad) }
                    Dato("Esfuerzo", (a.estimado ? "≈ " : "") + F.n(a.esfuerzo, 1), "de 21", .esf)
                }
                .tarjeta()
                if pulso.count >= 10 {
                    Titulo("Pulso")
                    CurvaPulso(p: pulso, a: a.a, b: a.b, maximo: maximo).frame(height: 160).tarjeta()
                }
                if let z = a.zonas {
                    Titulo("Zonas")
                    VStack(alignment: .leading, spacing: 13) {
                        ZonasLista(z: z, maximo: maximo, fuera: max(0, a.minutos - z.reduce(0, +)))
                        if a.minutos - z.reduce(0, +) >= 1 { Text("Fuera: descansos y ratos sin lecturas del reloj.").nota() }
                    }
                    .tarjeta()
                }
                if a.estimado { Text("No hubo pulso suficiente. El esfuerzo se estimó por la duración.").nota().padding(.horizontal, 6) }
                if let t = Textos.abierto(a) { Text(t).nota().padding(.horizontal, 6) }
            }
            .padding(.horizontal, 16).padding(.bottom, 32)
        }
        .background(Color.fondo.ignoresSafeArea())
        .navigationTitle("\(d % 100) de \(F.meses[d / 100 % 100 - 1])" + (d / 10000 == e.hoy / 10000 ? "" : " de \(d / 10000)")).navigationBarTitleDisplayMode(.inline)
        .task { pulso = await e.pulso(de: a) }
    }
}

/// Pulso del entrenamiento, con el color de la zona en que iba.
struct CurvaPulso: View {
    let p: [Muestra], a: Double, b: Double, maximo: Double

    /// Hasta 160 puntos: con miles de lecturas la línea se ensucia.
    private var puntos: [Muestra] {
        let paso = max(20, (b - a) / 160)
        return Dictionary(grouping: p) { Int(($0.t - a) / paso) }.sorted { $0.key < $1.key }.map { Muestra(t: Est.media($0.value.map(\.t)), v: Est.media($0.value.map(\.v))) }
    }

    var body: some View {
        let q = puntos
        Canvas { g, s in
            let lo = ((q.map(\.v).min() ?? 60) / 20).rounded(.down) * 20, hi = max(lo + 40, ((q.map(\.v).max() ?? 160) / 20).rounded(.up) * 20)
            let ancho = s.width - 34, base = s.height - 22
            func y(_ v: Double) -> CGFloat { base - CGFloat((v - lo) / (hi - lo)) * (base - 8) }
            func x(_ t: Double) -> CGFloat { CGFloat((t - a) / max(1, b - a)) * ancho }
            for v in stride(from: lo, through: hi, by: hi - lo > 80 ? 40 : 20) {
                var l = Path(); l.move(to: CGPoint(x: 0, y: y(v))); l.addLine(to: CGPoint(x: ancho, y: y(v)))
                g.stroke(l, with: .color(.linea), lineWidth: 1)
                g.draw(Text(F.n(v)).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width, y: y(v)), anchor: .trailing)
            }
            for (m, n) in zip(q, q.dropFirst()) where n.t - m.t < 600 {
                let z = Motor.zona((m.v + n.v) / 2, maximo)
                var l = Path(); l.move(to: CGPoint(x: x(m.t), y: y(m.v))); l.addLine(to: CGPoint(x: x(n.t), y: y(n.v)))
                g.stroke(l, with: .color(z == 0 ? .sub : ZonaPulso.color(z - 1)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            }
            g.draw(Text(F.hora(a)).font(.caption).foregroundColor(.sub), at: CGPoint(x: 0, y: s.height - 6), anchor: .leading)
            g.draw(Text(F.hora(b)).font(.caption).foregroundColor(.sub), at: CGPoint(x: ancho, y: s.height - 6), anchor: .trailing)
        }
        .accessibilityElement().accessibilityLabel("Pulso del entrenamiento")
        .accessibilityValue(p.isEmpty ? "" : "Entre \(F.n(p.map(\.v).min()!)) y \(F.n(p.map(\.v).max()!)) latidos por minuto")
    }
}
