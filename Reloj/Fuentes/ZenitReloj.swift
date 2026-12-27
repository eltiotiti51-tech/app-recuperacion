import SwiftUI
import WatchKit

@main
struct ZenitReloj: App {
    @WKApplicationDelegateAdaptor(Delegado.self) private var delegado
    var body: some Scene { WindowGroup { if Demo.pase { Pase() } else { NavigationView { Inicio() } } } }
}

/// "-demo -ver pulso -fase midiendo" deja una pantalla fija para las capturas de prueba.
enum Demo {
    private static func valor(_ k: String) -> String? {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
    }
    static let si = ProcessInfo.processInfo.arguments.contains("-demo")
    static let pase = ProcessInfo.processInfo.arguments.contains("-pase")
    static var ver = valor("-ver"), fase = valor("-fase"), hora = valor("-hora").flatMap(Int.init)
    static let chico = ProcessInfo.processInfo.arguments.contains("-chico") || pase
    static var pulso: Int? { fase == nil ? nil : 59 }
    static var quedan: Double? { fase == nil ? nil : 48 }
}

/// Todas las funciones, en sus cuatro grupos. Las que faltan se ven apagadas.
enum Funcion: String, CaseIterable, Identifiable {
    case pulso, depie, pecho, reflejos, equilibrio, angulo
    case pesas, bajada, escalon, salto, escalera, moto
    case siesta, alarma, respirar
    var id: String { rawValue }

    var nombre: String {
        ["pulso": "Pulso", "depie": "De pie", "pecho": "Pecho", "reflejos": "Reflejos", "equilibrio": "Equilibrio", "angulo": "Ángulo", "pesas": "Pesas", "bajada": "Bajada",
         "escalon": "Escalón", "salto": "Salto", "escalera": "Escalera", "moto": "Moto", "siesta": "Siesta", "alarma": "Alarma", "respirar": "Respirar"][rawValue]!
    }
    var icono: String { ["pulso": "corazon", "depie": "pie", "reflejos": "rayo", "pesas": "pesa", "bajada": "baja", "siesta": "luna", "respirar": "flor"][rawValue] ?? rawValue }
    var lista: Bool { [.pulso, .depie, .reflejos, .bajada, .siesta, .respirar].contains(self) }

    @ViewBuilder var vista: some View {
        switch self {
        case .pulso: PulsoView()
        case .depie: DePieView()
        case .reflejos: ReflejosView()
        case .bajada: BajadaView()
        case .siesta: SiestaView()
        case .respirar: RespirarView()
        default: EmptyView()
        }
    }
}

enum Grupo: String, CaseIterable, Identifiable {
    case medir = "Medir", entrenar = "Entrenar", descanso = "Descanso", anotar = "Anotar"
    var id: String { rawValue }
    var funciones: [Funcion] {
        switch self {
        case .medir: return [.pulso, .depie, .pecho, .reflejos, .equilibrio, .angulo]
        case .entrenar: return [.pesas, .bajada, .escalon, .salto, .escalera, .moto]
        case .descanso: return [.siesta, .alarma, .respirar]
        case .anotar: return []
        }
    }
    var c: Color { [.medir: .rosa, .entrenar: .verde, .descanso: .morado, .anotar: .ambar][self]! }
    var fin: Color { [.medir: Color(red: 0.8, green: 0.14, blue: 0.3), .entrenar: Color(red: 0.07, green: 0.56, blue: 0.21), .descanso: Color(red: 0.31, green: 0.3, blue: 0.82), .anotar: Color(red: 0.88, green: 0.54, blue: 0)][self]! }
    var icono: String { [.medir: "corazon", .entrenar: "pesa", .descanso: "luna", .anotar: "mas"][self]! }
}

/// Muestra todas las pantallas seguidas, en 38 mm, para revisarlas de una vez.
private struct Pase: View {
    private static let q: [(String, String?, Int?)] = [("grupos", nil, nil), ("respirar", "listo", nil), ("inicio", nil, 7), ("inicio", nil, 14), ("inicio", nil, 19), ("inicio", nil, 22), ("Medir", nil, nil), ("Entrenar", nil, nil), ("Descanso", nil, nil), ("anotar", nil, nil),
        ("pulso", nil, nil), ("pulso", "midiendo", nil), ("pulso", "listo", nil), ("depie", nil, nil), ("depie", "midiendo", nil), ("depie", "listo", nil), ("reflejos", nil, nil), ("reflejos", "midiendo", nil), ("reflejos", "listo", nil),
        ("bajada", nil, nil), ("bajada", "midiendo", nil), ("bajada", "listo", nil), ("siesta", nil, nil), ("siesta", "midiendo", nil), ("respirar", nil, nil), ("respirar", "midiendo", nil), ("respirar", "listo", nil)]
    @State private var i = 0

    var body: some View {
        let x = Pase.q[i]
        Demo.fase = x.1
        Demo.hora = x.2
        return NavigationView {
            Group {
                if let g = Grupo(rawValue: x.0) { GrupoView(x: g).enChico() } else if let f = Funcion(rawValue: x.0) { f.vista.enChico() } else if x.0 == "grupos" {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) { ForEach(Grupo.allCases) { TarjetaGrupo(x: $0, alto: 69) } }.enChico()
                } else if x.0 == "anotar" { AnotarView().enChico() } else { Inicio() }
            }
            .id(i)
            .overlay(Text("\(i)").font(.system(size: 9)).foregroundColor(.yellow), alignment: .bottomTrailing)
        }
        .onReceive(Timer.publish(every: 8, on: .main, in: .common).autoconnect()) { _ in i = (i + 1) % Pase.q.count }
    }
}

struct Inicio: View {
    @State private var sinPermiso = false
    @State private var abierta: String? = Demo.ver
    @State private var vuelta = 0
    @Environment(\.scenePhase) private var fase

    var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(spacing: 10) {
                    Ahora(abierta: $abierta).id(vuelta).frame(height: max(120, g.size.height - 8))
                    if sinPermiso { Text("Falta el permiso de Salud. Actívalo en Ajustes > Salud > Apps.").font(.system(size: z(14))).foregroundColor(.ambar) }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                        ForEach(Grupo.allCases) { x in
                            NavigationLink(tag: x.rawValue, selection: $abierta) { destino(x) } label: { TarjetaGrupo(x: x, alto: max(62, g.size.height / 2 - 6)) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .enChico()
        .background(directos)
        .navigationTitle("Zenit")
        .task { if !Demo.si { sinPermiso = !(await Salud.una.pedir()) } }
        .onChange(of: abierta) { if $0 == nil { vuelta += 1 } }
        .onChange(of: fase) { if $0 == .active { vuelta += 1 } }
    }

    /// Enlaces sin dibujo, para abrir una función desde el anillo.
    private var directos: some View {
        Group {
        ForEach([Grupo.entrenar, .descanso]) { x in NavigationLink(tag: "g" + x.rawValue, selection: $abierta) { GrupoView(x: x).enChico() } label: { EmptyView() }.buttonStyle(.plain).opacity(0).accessibilityHidden(true) }
        NavigationLink(tag: "anotar", selection: $abierta) { AnotarView().enChico() } label: { EmptyView() }.buttonStyle(.plain).opacity(0).accessibilityHidden(true)
        ForEach(Funcion.allCases.filter(\.lista)) { f in
            NavigationLink(tag: f.rawValue, selection: $abierta) { f.vista.enChico() } label: { EmptyView() }.buttonStyle(.plain).opacity(0).accessibilityHidden(true)
        }
        }
    }

    @ViewBuilder private func destino(_ x: Grupo) -> some View {
        if x == .anotar { AnotarView() } else { GrupoView(x: x).enChico() }
    }
}

private struct TarjetaGrupo: View {
    let x: Grupo, alto: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Icono(n: x.icono, lado: 24)
            Spacer(minLength: 0)
            Text(x.rawValue).font(.system(size: z(15), weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundColor(x == .anotar ? Color(red: 0.17, green: 0.09, blue: 0) : .white)
        .padding(z(10)).frame(maxWidth: .infinity, alignment: .leading).frame(height: alto)
        .background(LinearGradient(colors: [x.c, x.fin], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

/// Solo lo que toca a esta hora.
private struct Ahora: View {
    @Binding var abierta: String?

    var body: some View {
        let h = Demo.hora ?? Calendar.current.component(.hour, from: Date())
        if h >= 5, h < 13 { manana } else if h >= 13, h < 17 { una(.siesta, .morado, "\(Siesta.una.minutos) minutos") }
        else if h >= 17, h < 21 { una(.bajada, .verde, "Al terminar") } else { una(.respirar, .morado, "Antes de dormir") }
    }

    private func una(_ f: Funcion, _ c: Color, _ d: String) -> some View {
        Button { abierta = f.rawValue } label: {
            Anillo(f: 1, c: c) { VStack(spacing: 4) { Icono(n: f.icono, lado: 30).foregroundColor(c); Cifra(v: f.nombre, d: d, t: 20) } }
        }
        .buttonStyle(.plain)
    }

    private var manana: some View {
        let q: [Funcion] = [.pulso, .depie, .reflejos], hechas = q.filter { Demo.si ? $0 == .pulso : Historial.deHoy($0.rawValue) != nil }, sigue = q.first { !hechas.contains($0) }
        return Button { abierta = (sigue ?? .pulso).rawValue } label: {
            ZStack {
                ForEach(Array(q.enumerated()), id: \.offset) { i, f in
                    let a = Double(i) / 3 + 0.032, b = Double(i + 1) / 3 - 0.032
                    Circle().trim(from: a, to: b).stroke(Color.rosa.opacity(hechas.contains(f) ? 1 : 0.24), style: StrokeStyle(lineWidth: z(13), lineCap: .round)).rotationEffect(.degrees(-90))
                }
                VStack(spacing: 1) {
                    if let s = sigue {
                        Cifra(v: "\(hechas.count) de 3", t: 30)
                        Text("Sigue: \(s.nombre.lowercased())").font(.system(size: z(12), weight: .semibold)).foregroundColor(.rosa).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, z(7))
                    } else { Cifra(v: "\(Int((Historial.deHoy("pulso") ?? 0).rounded()))", d: "Mañana lista", t: 38, c: .verde) }
                }
                .padding(z(19))
            }
            .padding(7).contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

struct GrupoView: View {
    let x: Grupo
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)], spacing: 5) {
                ForEach(x.funciones) { f in
                    if f.lista { NavigationLink { f.vista } label: { cuadro(f) }.buttonStyle(.plain) } else { cuadro(f).opacity(0.38).accessibilityLabel("\(f.nombre), pronto") }
                }
            }
        }
        .navigationTitle(x.rawValue)
    }

    private func cuadro(_ f: Funcion) -> some View {
        VStack(alignment: .leading, spacing: z(4)) {
            Icono(n: f.icono, lado: 13).foregroundColor(.black).frame(width: z(22), height: z(22)).background(x.c, in: Circle())
            Text(f.nombre).font(.system(size: z(14), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
        }
        .padding(.horizontal, z(8)).padding(.vertical, z(5)).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tarjeta, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

struct SiestaView: View {
    @ObservedObject private var s = Siesta.una
    @State private var ahora = Date()
    @State private var giro = 20.0

    var body: some View {
        Group {
            if s.sonando {
                VStack(spacing: 10) { Icono(n: "luna", lado: 40).foregroundColor(.morado); Text("Hora de despertar").font(.headline); Button("Listo") { s.parar() }.buttonStyle(Boton(c: .morado)) }
            } else if let f = Demo.fase == "midiendo" ? ahora.addingTimeInterval(1100) : s.hasta, f > ahora {
                VStack(spacing: 6) {
                    Anillo(f: f.timeIntervalSince(ahora) / (Double(s.minutos) * 60), c: .morado, grueso: 11) { Cifra(v: reloj(f.timeIntervalSince(ahora)), d: "Hasta \(hora(f))", t: 32) }
                    Button("Cancelar") { s.parar() }.font(.system(size: z(15), weight: .medium)).foregroundColor(.gris).buttonStyle(.plain).frame(height: z(24))
                }
            } else {
                VStack(spacing: 6) {
                    Cifra(v: "\(s.minutos) min", d: "Gira la corona", t: 48)
                    if let e = s.error { Text(e).font(.system(size: z(13))).foregroundColor(.ambar).multilineTextAlignment(.center) }
                    Button("Dormir") { s.empezar() }.buttonStyle(Boton(c: .morado))
                }
                .padding(.horizontal, 4)
                .focusable()
                .digitalCrownRotation($giro, from: 5, through: 90, by: 5, sensitivity: .low, isHapticFeedbackEnabled: true)
                .onChange(of: giro) { s.minutos = Int($0 / 5) * 5 }
            }
        }
        .navigationTitle("Siesta")
        .onAppear { giro = Double(s.minutos) }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { ahora = $0 }
    }

    private func hora(_ d: Date) -> String { let c = Calendar.current.dateComponents([.hour, .minute], from: d); return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0) }
}

struct AnotarView: View {
    @State private var n: [Anotable: Int] = [:]
    @State private var ocupado = false
    @State private var falla = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) { circulo(.tragos, .ambar, "copa", "Tragos"); circulo(.tazas, .cafe, "taza", "Cafés") }
            Text(falla ? "No se guardó. Revisa el permiso de Salud." : "Toca para sumar 1").font(.system(size: z(13))).foregroundColor(falla ? .ambar : .gris).multilineTextAlignment(.center)
            Button("Deshacer") { Task { await hacer { await Salud.una.deshacer() } } }
                .font(.system(size: z(15), weight: .semibold)).buttonStyle(.plain).frame(maxWidth: .infinity).frame(height: z(32)).background(Color(white: 0.17), in: Capsule())
                .padding(.horizontal, 24).disabled(ocupado || n.values.reduce(0, +) == 0).opacity(n.values.reduce(0, +) == 0 ? 0.4 : 1)
        }
        .navigationTitle("Anotar")
        .task { if Demo.si { n = [.tragos: 3, .tazas: 2] } else { await leer() } }
    }

    private func circulo(_ x: Anotable, _ c: Color, _ i: String, _ t: String) -> some View {
        Button { Task { await hacer { await Salud.una.sumar(x) } } } label: {
            VStack(spacing: 3) {
                Anillo(f: Double(n[x] ?? 0) / 6, c: c, grueso: 8) { Cifra(v: "\(n[x] ?? 0)", t: 30) }.aspectRatio(1, contentMode: .fit)
                HStack(spacing: 4) { Icono(n: i, lado: 15).foregroundColor(c); Text(t).font(.system(size: z(14), weight: .medium)) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(ocupado).accessibilityLabel("\(t): \(n[x] ?? 0). Sumar uno")
    }

    private func hacer(_ f: @escaping () async -> Bool) async {
        ocupado = true
        falla = !(await f())
        WKInterfaceDevice.current().play(falla ? .failure : .click)
        await leer()
        ocupado = false
    }

    private func leer() async {
        for x in Anotable.allCases { n[x] = Salud.una.cuantos(x, await Salud.una.deHoy(x)) }
    }
}
