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
    /// "-hora 6" muestra los primeros días, sin con qué comparar.
    static var habitual: Double? { hora == 6 ? nil : ver2 == "reflejos" ? 281 : 57 }
    static var ver2: String?
}

/// Todas las funciones, en sus cuatro grupos. Las que faltan se ven apagadas.
enum Funcion: String, CaseIterable, Identifiable {
    case pulso, depie, pecho, reflejos, equilibrio, angulo
    case pesas, bajada, escalon, salto, escalera, moto
    case siesta, alarma, respirar
    var id: String { rawValue }

    var nombre: String {
        ["pulso": "Pulso", "depie": "De pie", "pecho": "Pecho", "reflejos": "Reflejos", "equilibrio": "Equilibrio", "angulo": "Ángulo", "pesas": "Pesas", "bajada": "Bajada",
         "escalon": "Escalón", "salto": "Salto", "escalera": "Escalera", "moto": "Moto", "siesta": "Siesta", "alarma": "Alarma", "respirar": "Calma"][rawValue]!
    }
    var icono: String { ["pulso": "corazon", "depie": "pie", "reflejos": "rayo", "pesas": "pesa", "bajada": "baja", "siesta": "luna", "respirar": "viento"][rawValue] ?? rawValue }
    var lista: Bool { [.pulso, .depie, .reflejos, .pesas, .bajada, .siesta, .respirar].contains(self) }
    var c: Color {
        switch self {
        case .pulso, .pecho: return .rosa
        case .depie, .moto: return .celeste
        case .reflejos: return .amarillo
        case .equilibrio, .angulo: return .azul
        case .siesta, .respirar: return .morado
        case .alarma: return .ambar
        default: return .verde
        }
    }
    /// Lo último que midió, para verlo en el menú.
    var ultimo: String {
        if Demo.si { return ["pulso": "58", "reflejos": "284", "bajada": "33"][rawValue] ?? "" }
        guard let v = Historial.todos(rawValue).last?.v else { return "" }
        return self == .depie ? String(format: "%+d", Int(v.rounded())) : "\(Int(v.rounded()))"
    }

    @ViewBuilder var vista: some View {
        switch self {
        case .pulso: PulsoView()
        case .depie: DePieView()
        case .reflejos: ReflejosView()
        case .bajada: BajadaView()
        case .siesta: SiestaView()
        case .pesas: PesasView()
        case .respirar: CalmaView()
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
    var icono: String { [.medir: "corazon", .entrenar: "pesa", .descanso: "luna", .anotar: "mas"][self]! }
}

/// Muestra todas las pantallas seguidas, en 38 mm, para revisarlas de una vez.
private struct Pase: View {
    private static let q: [(String, String?, Int?)] = [("pesas", "descanso", nil), ("anotar", nil, nil), ("pulso", "listo", 5), ("pesas", nil, nil), ("pesas", "midiendo", nil), ("inicio", "sinsueno", 8), ("inicio", nil, 7), ("inicio", "sin88", 7), ("inicio", nil, 15), ("inicio", nil, 22), ("menu", nil, nil), ("Medir", nil, nil), ("Entrenar", nil, nil), ("Descanso", nil, nil),
        ("pulso", nil, nil), ("pulso", "midiendo", nil), ("pulso", "listo", 6), ("pulso", "listo", nil), ("depie", nil, nil), ("depie", "midiendo", nil), ("depie", "listo", nil), ("reflejos", nil, nil), ("reflejos", "midiendo", nil), ("reflejos", "listo", nil),
        ("bajada", nil, nil), ("bajada", "midiendo", nil), ("bajada", "listo", nil), ("siesta", nil, nil), ("siesta", "midiendo", nil), ("respirar", nil, nil), ("respirar", "midiendo", nil), ("respirar", "listo", nil),
        ("pesas", "listo", nil)]
    @State private var i = 0

    var body: some View {
        let x = Pase.q[i]
        Demo.fase = x.1
        Demo.hora = x.2
        Demo.ver2 = x.0
        return NavigationView {
            Group {
                if let g = Grupo(rawValue: x.0) { GrupoView(x: g).enChico() } else if let f = Funcion(rawValue: x.0) { f.vista.enChico() }
                else if x.0 == "menu" { ScrollView { VStack(spacing: z(5)) { ForEach(Grupo.allCases) { Fila(icono: $0.icono, c: $0.c, t: $0.rawValue) } } }.enChico() }
                else if x.0 == "anotar" { AnotarView().enChico() } else { Inicio() }
            }
            .id(i)
            .overlay(Text("\(i)").font(.system(size: 9)).foregroundColor(.yellow), alignment: .bottomTrailing)
        }
        .onReceive(Timer.publish(every: 6, on: .main, in: .common).autoconnect()) { _ in i = (i + 1) % Pase.q.count }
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
                VStack(spacing: z(5)) {
                    Ahora(abierta: $abierta).id(vuelta).frame(height: max(110, g.size.height - 4))
                    if sinPermiso { Text("Falta el permiso de Salud. Actívalo en Ajustes > Salud > Apps.").font(.system(size: z(14))).foregroundColor(.ambar) }
                    ForEach(Grupo.allCases) { x in
                        NavigationLink(tag: x.rawValue, selection: $abierta) { destino(x) } label: { Fila(icono: x.icono, c: x.c, t: x.rawValue) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .enChico()
        .background(directos)
        .navigationTitle("Zenit")
        .task { if !Demo.si { sinPermiso = !(await Salud.una.pedir()); vuelta += 1 } }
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

/// Solo lo que toca a esta hora.
private struct Ahora: View {
    @Binding var abierta: String?
    @State private var m = Manana()
    @ObservedObject private var pesas = Pesas.una

    var body: some View {
        let h = Demo.hora ?? Calendar.current.component(.hour, from: Date())
        Group {
            if pesas.activa { una(.pesas, "En curso") }
            else if h >= 5, h < 13 { manana }
            else if h >= 13, h < 21 {
                VStack(spacing: z(5)) {
                    una(.pesas, "Empezar")
                    Button { abierta = "anotar" } label: { Fila(icono: "taza", c: .cafe, t: "Anotar") }.buttonStyle(.plain)
                }
            } else { una(.respirar, m.dormir.map { "Duerme \($0)" } ?? "Antes de dormir") }
        }
        .task { m = Demo.si ? (Demo.fase == "sinsueno" ? Manana(pulso: 52) : Manana(recuperacion: Demo.fase == "sin88" ? nil : 88, sueno: 472, hrv: 62, pulso: 52, dormir: "23:40")) : await Salud.una.manana() }
    }

    private func una(_ f: Funcion, _ d: String) -> some View {
        Button { abierta = f.rawValue } label: { Anillo(f: 1, c: f.c, icono: f.icono) { Cifra(v: f.nombre, d: d, t: 26) } }.buttonStyle(.plain)
    }

    /// Arriba el dato principal, abajo los que falten. Nada se estima: lo que no está en Salud no se muestra.
    private var manana: some View {
        let q: [Funcion] = [.pulso, .reflejos], sigue = Demo.si ? .reflejos : q.first { Historial.deHoy($0.rawValue) == nil }
        return VStack(spacing: z(3)) {
            Text("Buenos días").font(.system(size: z(15), weight: .semibold)).foregroundColor(.verde).frame(maxWidth: .infinity, alignment: .leading)
            Button { abierta = (sigue ?? .pulso).rawValue } label: {
                if let r = m.recuperacion {
                    let c: Color = r >= 67 ? .verde : r >= 34 ? .ambar : .rosa
                    VStack(spacing: z(2)) {
                        Anillo(f: Double(r) / 100, c: c) { Text("\(r)").font(.system(size: z(46), weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5) }
                        Text("Recuperación").font(.system(size: z(13), weight: .semibold)).foregroundColor(c)
                    }
                }
                else if let s = m.sueno { Anillo(f: Double(s) / 480, c: .morado, icono: "luna") { Cifra(v: "\(s / 60)h\(String(format: "%02d", s % 60))", d: "Sueño", t: 34, c: .morado) } }
                else if let p = m.pulso { Anillo(f: 1, c: .rosa, icono: "corazon") { Cifra(v: "\(p)", d: "En reposo", t: 44, c: .rosa) } }
                else { Anillo(f: 0, c: .rosa, icono: "corazon") { Cifra(v: "Pulso", d: "2 minutos", t: 24, c: .rosa) } }
            }
            .buttonStyle(.plain)
            HStack {
                if m.recuperacion != nil, let s = m.sueno { chico("\(s / 60)h\(String(format: "%02d", s % 60))", "Sueño", .morado) }
                if let v = m.hrv { chico("\(v)", "HRV", .celeste) }
                if m.recuperacion != nil || m.sueno != nil, let v = m.pulso { chico("\(v)", "Pulso", .rosa) }
                if m.recuperacion == nil { chico(sigue?.nombre ?? "Listo", sigue == nil ? "Mañana" : "Sigue", .verde) }
            }
        }
    }

    private func chico(_ v: String, _ d: String, _ c: Color) -> some View {
        VStack(spacing: 0) {
            Text(v).font(.system(size: z(16), weight: .semibold)).monospacedDigit()
            Text(d).font(.system(size: z(11), weight: .semibold)).foregroundColor(c)
        }
        .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity)
    }
}

struct GrupoView: View {
    let x: Grupo
    var body: some View {
        ScrollView {
            VStack(spacing: z(5)) {
                // Primero las que ya funcionan.
                ForEach(x.funciones.filter(\.lista)) { f in NavigationLink { f.vista } label: { Fila(icono: f.icono, c: f.c, t: f.nombre, d: f.ultimo) }.buttonStyle(.plain) }
                ForEach(x.funciones.filter { !$0.lista }) { Fila(icono: $0.icono, c: .gris, t: $0.nombre, d: "Pronto", activa: false) }
            }
        }
        .navigationTitle(x.rawValue)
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
                    Anillo(f: f.timeIntervalSince(ahora) / (Double(s.minutos) * 60), c: .morado, icono: "luna") { Cifra(v: reloj(f.timeIntervalSince(ahora)), d: "Hasta \(hora(f))", t: 32) }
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
        ScrollView {
            VStack(spacing: z(5)) {
                fila(.tazas, .cafe, "taza", "Café", "\(n[.tazas] ?? 0) hoy")
                fila(.agua, .azul, "gota", "Agua", "\((n[.agua] ?? 0) * 250) ml")
                fila(.tragos, .rosa, "copa", "Trago", "\(n[.tragos] ?? 0) hoy")
                if falla { Text("No se guardó. Revisa el permiso de Salud.").font(.system(size: z(13))).foregroundColor(.ambar).multilineTextAlignment(.center) }
                Button("Deshacer el último") { Task { await hacer { await Salud.una.deshacer() } } }
                    .font(.system(size: z(14), weight: .medium)).foregroundColor(.gris).buttonStyle(.plain).frame(height: z(28))
                    .disabled(ocupado || n.values.reduce(0, +) == 0).opacity(n.values.reduce(0, +) == 0 ? 0.4 : 1)
            }
        }
        .navigationTitle("Anotar")
        .task { if Demo.si { n = [.tragos: 0, .tazas: 1, .agua: 3] } else { await leer() } }
    }

    private func fila(_ x: Anotable, _ c: Color, _ i: String, _ t: String, _ d: String) -> some View {
        Button { Task { await hacer { await Salud.una.sumar(x) } } } label: {
            HStack(spacing: z(8)) {
                Icono(n: i, lado: 20).foregroundColor(c).frame(width: z(24))
                VStack(alignment: .leading, spacing: 0) {
                    Text(t).font(.system(size: z(16), weight: .semibold))
                    Text(d).font(.system(size: z(12), weight: .medium)).monospacedDigit().foregroundColor(.gris)
                }
                Spacer(minLength: 0)
                Icono(n: "mas", lado: 14).foregroundColor(c).frame(width: z(30), height: z(30)).background(Color(white: 0.2), in: Circle())
            }
            .padding(.horizontal, z(9)).frame(height: z(46)).tarjeta().contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(ocupado).accessibilityLabel("\(t), \(d). Sumar uno")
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
