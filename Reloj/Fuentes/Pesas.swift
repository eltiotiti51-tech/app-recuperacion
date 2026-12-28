import HealthKit
import SwiftUI
import WatchKit

/// Entrenamiento de fuerza. Vive fuera de la pantalla: sigue aunque se cambie de vista o se baje la muñeca.
/// Las series se anotan en Hevy; Zenit del iPhone junta las dos cosas por la hora.
@MainActor
final class Pesas: ObservableObject {
    static let una = Pesas()
    let p = Pulsometro()
    struct Resumen { var minutos: Int, series: Int, kcal: Int, pulso: Int?, guardado: Bool }

    @Published private(set) var inicio: Date?
    @Published private(set) var series = 0
    @Published private(set) var descansa: Date?
    @Published private(set) var olvido = false
    @Published var fin: Resumen?
    @Published var dura = UserDefaults.standard.object(forKey: "descanso") as? Int ?? 150 { didSet { UserDefaults.standard.set(dura, forKey: "descanso") } }
    private var reloj: Timer?
    private var toque = Date()
    static let descansos = [60, 90, 120, 150, 180, 240]

    var activa: Bool { inicio != nil }

    func empezar() {
        guard inicio == nil else { return }
        p.empezar(.traditionalStrengthTraining)
        guard p.error == nil else { return }
        (series, descansa, fin) = (0, nil, nil)
        seguir(desde: Date())
        vibrar(.start)
    }

    private func seguir(desde t: Date) {
        (inicio, toque, olvido) = (t, Date(), false)
        p.alCortarse = { [weak self] in Task { await self?.terminar() } }
        reloj?.invalidate()
        reloj = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in Task { @MainActor in Pesas.una.paso() } }
    }

    /// Un toque: termina la serie y parte el descanso, o lo corta si ya descansaste.
    func tocar() {
        guard activa else { return }
        (toque, olvido) = (Date(), false)
        if descansa == nil { series += 1; descansa = Date(); vibrar(.click) } else { descansa = nil; vibrar(.start) }
    }

    private func paso() {
        if let d = descansa, Date().timeIntervalSince(d) >= Double(dura) { descansa = nil; toque = Date(); vibrar(.notification) }
        if !olvido, Date().timeIntervalSince(toque) > 20 * 60 { olvido = true; vibrar(.notification) }
        objectWillChange.send()
    }

    var quedan: Double { descansa.map { max(0, Double(dura) - Date().timeIntervalSince($0)) } ?? 0 }

    /// Cuánto ha bajado el pulso desde lo más alto de la serie.
    var bajada: Int? {
        guard let d = descansa, let v = p.pulso else { return nil }
        guard let alto = p.lecturas.filter({ $0.t > d.addingTimeInterval(-20) }).map(\.v).max() else { return nil }
        return max(0, Int(alto.rounded()) - v)
    }

    func terminar() async {
        guard let i = inicio else { return }
        inicio = nil
        reloj?.invalidate()
        (reloj, descansa, p.alCortarse) = (nil, nil, nil)
        let v = p.lecturas.map(\.v), kcal = Int(p.kcal.rounded()), minutos = Int(Date().timeIntervalSince(i) / 60)
        // Menos de un minuto fue un toque sin querer.
        guard minutos >= 1 else { p.parar(); return }
        let ok = await p.guardar()
        fin = Resumen(minutos: minutos, series: series, kcal: kcal, pulso: v.isEmpty ? nil : Int((v.reduce(0, +) / Double(v.count)).rounded()), guardado: ok)
        vibrar(ok ? .success : .failure)
    }

    /// Solo se retoma un entrenamiento; una medición a medias se descarta.
    func retomar() {
        Salud.una.almacen.recoverActiveWorkoutSession { s, _ in
            guard let s else { return }
            Task { @MainActor in
                guard s.workoutConfiguration.activityType == .traditionalStrengthTraining, let t = self.p.retomar(s) else {
                    s.end()
                    s.associatedWorkoutBuilder().discardWorkout()
                    return
                }
                self.seguir(desde: t)
            }
        }
    }

    private func vibrar(_ h: WKHapticType) { WKInterfaceDevice.current().play(h) }
}

struct PesasView: View {
    @ObservedObject private var x = Pesas.una
    @ObservedObject private var p = Pesas.una.p
    @State private var seguro = false

    var body: some View {
        Group {
            if let r = Demo.fase == "listo" ? Pesas.Resumen(minutos: 58, series: 18, kcal: 312, pulso: 118, guardado: true) : x.fin { resumen(r) }
            else if x.activa || Demo.fase != nil { enCurso }
            else { antes }
        }
        .navigationTitle("Pesas")
    }

    private var antes: some View {
        ScrollView {
            VStack(spacing: z(7)) {
                Icono(n: "pesa", lado: 26).foregroundColor(.verde)
                Text(p.error ?? "Anota en Hevy. Aquí toca la pantalla al terminar cada serie.").font(.system(size: z(15))).foregroundColor(p.error == nil ? .white : .ambar).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button("Empezar") { x.empezar() }.buttonStyle(Boton(c: .verde))
                Button { x.dura = Pesas.descansos.first { $0 > x.dura } ?? Pesas.descansos[0] } label: { Fila(icono: "alarma", c: .verde, t: "Descanso", d: reloj(Double(x.dura))) }.buttonStyle(.plain)
                Text("Úsala en vez de Entreno, no a la vez.").font(.system(size: z(12))).foregroundColor(.gris).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4)
        }
    }

    private var enCurso: some View {
        let descanso = Demo.fase == "descanso" || x.descansa != nil, quedan = Demo.fase == nil ? x.quedan : 68, dura = Demo.fase == nil ? Double(x.dura) : 150
        let pulso = (Demo.fase == nil ? p.pulso : descanso ? 118 : 142).map(String.init) ?? "--"
        let s = Demo.fase == nil ? x.series : 4
        return GeometryReader { g in
            ScrollView {
                VStack(spacing: z(5)) {
                    Button { x.tocar() } label: {
                        VStack(spacing: z(4)) {
                            if descanso {
                                Anillo(f: 1 - quedan / dura, c: .verde) { Cifra(v: reloj(quedan), d: "Descanso", t: 38) }
                                HStack(spacing: z(5)) {
                                    Dato(v: pulso, d: "Pulso", c: .rosa)
                                    Dato(v: (Demo.fase == nil ? x.bajada : 34).map { "−\($0)" } ?? "--", d: "Ha bajado", c: .verde)
                                }
                            } else {
                                Anillo(f: 1, c: .rosa, icono: "corazon") { Cifra(v: pulso, d: s == 0 ? "lpm" : s == 1 ? "1 serie" : "\(s) series", t: 44) }
                                HStack(spacing: z(5)) {
                                    Dato(v: Demo.fase == nil ? reloj(Date().timeIntervalSince(x.inicio ?? Date())) : "28:41", d: "Tiempo")
                                    Dato(v: "\(Demo.fase == nil ? Int(p.kcal) : 164)", d: "kcal", c: .cafe)
                                }
                            }
                        }
                        .frame(height: max(110, g.size.height - 2)).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if x.olvido { Text("Llevas 20 minutos sin una serie. ¿Sigues entrenando?").font(.system(size: z(13))).foregroundColor(.ambar).multilineTextAlignment(.center) }
                    Button("Terminar") { seguro = true }.buttonStyle(Boton(c: .rosa))
                }
            }
        }
        .confirmationDialog("¿Terminar y guardar?", isPresented: $seguro) {
            Button("Guardar") { Task { await x.terminar() } }
            Button("Seguir", role: .cancel) {}
        }
    }

    private func resumen(_ r: Pesas.Resumen) -> some View {
        ScrollView {
            VStack(spacing: z(5)) {
                HStack(spacing: z(5)) { Dato(v: "\(r.minutos)", d: "Minutos"); Dato(v: "\(r.series)", d: "Series", c: .verde) }
                HStack(spacing: z(5)) { Dato(v: "\(r.kcal)", d: "kcal", c: .cafe); Dato(v: r.pulso.map(String.init) ?? "--", d: "Pulso medio", c: .rosa) }
                Text(r.guardado ? "Guardado en Salud" : "No se guardó. Revisa el permiso de Salud.").font(.system(size: z(13), weight: .medium)).foregroundColor(r.guardado ? .verde : .ambar).multilineTextAlignment(.center)
                Button("Listo") { x.fin = nil }.buttonStyle(Boton(c: .verde))
            }
        }
    }
}
