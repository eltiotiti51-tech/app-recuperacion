import SwiftUI
import WatchKit

@main
struct ZenitReloj: App {
    var body: some Scene { WindowGroup { NavigationView { Inicio() } } }
}

extension Color {
    static let pulso = Color(red: 1, green: 0.392, blue: 0.51)
    static let ambar = Color(red: 1, green: 0.702, blue: 0.251)
    static let gris = Color(white: 0.6)
}

struct Inicio: View {
    @State private var medida: Int?
    @State private var tragos = 0
    @State private var tazas = 0
    @State private var sinPermiso = false
    @Environment(\.scenePhase) private var fase
    /// "-ver medir" abre directo una pantalla, para las capturas de prueba.
    @State private var abierta: String? = {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-ver").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
    }()

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                fila("medir", "heart.fill", .pulso, "Medir", medida.map { "Hoy: \($0) lpm" } ?? "Hoy: falta") { MedirView() }
                fila("anotar", "wineglass.fill", .ambar, "Anotar", tragos + tazas == 0 ? "Tragos y café" : "\(tragos) \(tragos == 1 ? "trago" : "tragos"), \(tazas) \(tazas == 1 ? "taza" : "tazas")") { AnotarView() }
                if sinPermiso { Text("Falta el permiso de Salud. Actívalo en Ajustes > Salud > Apps.").font(.footnote).foregroundColor(.gris) }
            }
        }
        .navigationTitle("Zenit")
        .task { await cargar(pedir: true) }
        .onChange(of: abierta) { if $0 == nil { Task { await cargar(pedir: false) } } }
        .onChange(of: fase) { if $0 == .active { Task { await cargar(pedir: false) } } }
    }

    private func cargar(pedir: Bool) async {
        if ProcessInfo.processInfo.arguments.contains("-demo") { return }
        if pedir { sinPermiso = !(await Salud.una.pedir()) }
        medida = await Salud.una.medicionDeHoy().map { Int($0.quantity.doubleValue(for: Salud.porMinuto).rounded()) }
        tragos = Salud.una.cuantos(.tragos, await Salud.una.deHoy(.tragos))
        tazas = Salud.una.cuantos(.tazas, await Salud.una.deHoy(.tazas))
    }

    private func fila<V: View>(_ id: String, _ icono: String, _ c: Color, _ n: String, _ d: String, @ViewBuilder _ destino: @escaping () -> V) -> some View {
        NavigationLink(tag: id, selection: $abierta, destination: destino) {
            HStack(spacing: 10) {
                Image(systemName: icono).font(.system(size: 16, weight: .semibold)).foregroundColor(.black).frame(width: 34, height: 34).background(c, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(n).font(.headline)
                    Text(d).font(.footnote).foregroundColor(.gris).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        }
    }
}

struct MedirView: View {
    @StateObject private var m = Medidor()

    var body: some View {
        Group {
            switch m.fase {
            case .listo:
                VStack(spacing: 10) {
                    Text("Acostado o sentado, sin hablar, 2 minutos.").font(.footnote).foregroundColor(.gris).multilineTextAlignment(.center)
                    Button("Empezar") { m.empezar() }.buttonStyle(.bordered).tint(.pulso)
                }
            case .midiendo:
                VStack(spacing: 6) {
                    ZStack {
                        Circle().stroke(Color.pulso.opacity(0.2), lineWidth: 9)
                        Circle().trim(from: 0, to: 1 - m.quedan / Medidor.duracion).stroke(Color.pulso, style: StrokeStyle(lineWidth: 9, lineCap: .round)).rotationEffect(.degrees(-90))
                        VStack(spacing: 0) {
                            Image(systemName: "heart.fill").font(.footnote).foregroundColor(.pulso)
                            Text(m.pulso.map(String.init) ?? "--").font(.system(size: 36, weight: .semibold, design: .rounded)).monospacedDigit()
                            Text(String(format: "%d:%02d", Int(m.quedan.rounded(.up)) / 60, Int(m.quedan.rounded(.up)) % 60)).font(.footnote).foregroundColor(.gris).monospacedDigit()
                        }
                    }
                    .padding(6)
                    Text("Quédate quieto").font(.footnote).foregroundColor(.gris)
                }
            case .guardado(let v):
                VStack(spacing: 6) {
                    (Text("\(v)").font(.system(size: 46, weight: .semibold, design: .rounded)) + Text(" lpm").font(.headline).foregroundColor(.gris))
                    Text("Guardado. Ahora abre Respirar 1 minuto para tu HRV.").font(.footnote).foregroundColor(.gris).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
            case .falla(let t):
                VStack(spacing: 10) {
                    Text(t).font(.footnote).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    Button("Repetir") { m.empezar() }.buttonStyle(.bordered).tint(.pulso)
                }
            }
        }
        .padding(.horizontal, 4)
        .navigationTitle("Medir")
        .onDisappear { if m.fase == .midiendo { m.cancelar() } }
        #if DEBUG
        .onAppear {
            let a = ProcessInfo.processInfo.arguments
            if a.contains("-midiendo") { m.demo(.midiendo) }
            if a.contains("-guardado") { m.demo(.guardado(58)) }
        }
        #endif
    }
}

struct AnotarView: View {
    var body: some View {
        TabView { ForEach(Anotable.allCases, id: \.self) { Contador(x: $0) } }
            .tabViewStyle(.page)
            .navigationTitle("Anotar")
    }
}

struct Contador: View {
    let x: Anotable
    @State private var n = 0
    @State private var guardado = 0
    @State private var estado = ""
    @State private var ocupado = false

    var body: some View {
        VStack(spacing: 8) {
            Text(x == .tragos ? "Tragos hoy" : "Tazas de café hoy").font(.footnote).foregroundColor(.gris)
            HStack {
                boton("minus", "Menos") { n = max(0, n - 1) }
                Text("\(n)").font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit().frame(maxWidth: .infinity)
                boton("plus", "Más") { n = min(30, n + 1) }
            }
            Button(estado.isEmpty ? "Guardar" : estado) { Task { await guardar() } }.buttonStyle(.bordered).tint(.ambar).disabled(ocupado || n == guardado)
        }
        .padding(.horizontal, 8)
        .task {
            if ProcessInfo.processInfo.arguments.contains("-demo") { n = 3; return }
            guardado = Salud.una.cuantos(x, await Salud.una.deHoy(x))
            n = guardado
        }
        .onChange(of: n) { if $0 != guardado { estado = "" } }
    }

    private func boton(_ i: String, _ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Image(systemName: i).font(.title3.weight(.semibold)).frame(width: 44, height: 44).background(Color(white: 0.17), in: Circle()) }
            .buttonStyle(.plain).disabled(ocupado).accessibilityLabel(t)
    }

    private func guardar() async {
        ocupado = true
        defer { ocupado = false }
        if await Salud.una.dejar(x, en: n) {
            guardado = n
            estado = "Guardado"
            WKInterfaceDevice.current().play(.success)
        } else {
            estado = "No se guardó"
            WKInterfaceDevice.current().play(.failure)
        }
    }
}
