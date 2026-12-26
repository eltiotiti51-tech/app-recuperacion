import SwiftUI

@main
struct RecuperacionApp: App {
    @StateObject private var e = Estado()
    @Environment(\.scenePhase) private var fase

    var body: some Scene {
        WindowGroup {
            Raiz().environmentObject(e)
                .environment(\.locale, Locale(identifier: "es_CL"))
                .onOpenURL { if $0.isFileURL { e.importar($0) } else if $0.scheme == "zenit" { e.ir = $0.host } }
                .onChange(of: fase) {
                    if $0 == .active { Task { await e.actualizar() } }
                    if $0 == .background, !e.demo { e.publicar(); Estado.pedirFondo() }
                }
                .task { await e.actualizar() }
        }
        .backgroundTask(.appRefresh(Estado.tareaFondo)) {
            await Estado.pedirFondo()
            await e.actualizar(forzar: true)
        }
    }
}

enum Ruta: String, Hashable { case recuperacion, sueno, esfuerzo, estres, edad, ajustes, vistas, mancuernas, receso, sobreMi, widgets, habitos }

struct Raiz: View {
    @EnvironmentObject var e: Estado
    @State private var pestana = Raiz.inicial.0
    @State private var camino: [Ruta] = Raiz.inicial.1

    /// Para las capturas de prueba: "-ver sueno".
    static let inicial: (Int, [Ruta]) = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ver"), i + 1 < a.count else { return (0, []) }
        return a[i + 1].hasPrefix("diario") ? (1, []) : a[i + 1] == "coach" ? (2, []) : (0, Ruta(rawValue: a[i + 1]).map { [$0] } ?? [])
    }()

    var body: some View {
        Group {
            if e.conectado { pestanas } else { Bienvenida() }
        }
        .alert(item: $e.aviso) { Alert(title: Text($0.titulo), message: Text($0.texto), dismissButton: .default(Text("Listo"))) }
        .confirmationDialog("Este archivo trae menos entrenamientos", isPresented: Binding(get: { e.reemplazo != nil }, set: { if !$0 { e.reemplazo = nil } }), titleVisibility: .visible, presenting: e.reemplazo) { r in
            Button("Reemplazar igual", role: .destructive) { e.usar(r.datos) }
            Button("Conservar los actuales", role: .cancel) {}
        } message: { r in Text("Trae \(r.nuevas) y ya tienes \(r.actuales).") }
    }

    private var pestanas: some View {
        TabView(selection: $pestana) {
            NavigationStack(path: $camino) {
                ResumenView(irA: { pestana = $0 }).navigationDestination(for: Ruta.self) { r in
                    switch r {
                    case .recuperacion: RecuperacionView()
                    case .sueno: SuenoView()
                    case .esfuerzo: EsfuerzoView()
                    case .estres: EstresView()
                    case .edad: EdadView()
                    case .ajustes: AjustesView()
                    case .vistas: VistasView()
                    case .mancuernas: MancuernasView()
                    case .receso: RecesoView()
                    case .sobreMi: SobreMiView()
                    case .widgets: WidgetsView()
                    case .habitos: HabitosView()
                    }
                }
            }
            .tabItem { Label("Resumen", systemImage: "heart.fill") }.tag(0)
            NavigationStack { DiarioView().navigationDestination(for: Ruta.self) { _ in HabitosView() } }.tabItem { Label("Diario", systemImage: "book.closed.fill") }.tag(1)
            NavigationStack { CoachView() }.tabItem { Label("Coach", systemImage: "bubble.left.fill") }.tag(2)
        }
        .tint(.coach)
        .onChange(of: e.ir) { _ in abrir() }
        .onAppear(perform: abrir)
    }

    private func abrir() {
        guard let x = e.ir else { return }
        pestana = 0
        camino = Ruta(rawValue: x).map { [$0] } ?? []
        e.ir = nil
    }
}

struct Bienvenida: View {
    @EnvironmentObject var e: Estado
    @State private var ocupado = false
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Image(systemName: "heart.circle.fill").font(.system(size: 64)).foregroundColor(.rec)
            Text("Tu recuperación, con tu Apple Watch").font(.largeTitle.bold())
            VStack(alignment: .leading, spacing: 16) {
                Label("Lee tu pulso, HRV, sueño y actividad desde Salud.", systemImage: "applewatch")
                Label("Todo se calcula en tu iPhone. Nada se envía, salvo lo que le preguntes al coach y, si conectas Domo, tu diario y tus horas de sueño.", systemImage: "lock.fill")
                Label("Las primeras semanas se calibra con tus datos.", systemImage: "gauge.medium")
            }
            .foregroundColor(.sub)
            Spacer()
            Button { ocupado = true; Task { await e.conectar(); ocupado = false } } label: {
                if ocupado { ProgressView().tint(.sobre) } else { Text("Conectar con Salud") }
            }
            .buttonStyle(BotonAncho(c: .rec)).disabled(ocupado)
            Text("Estimaciones para uso personal. No reemplazan una evaluación médica.").nota()
        }
        .padding(24).background(Color.fondo.ignoresSafeArea())
    }
}
