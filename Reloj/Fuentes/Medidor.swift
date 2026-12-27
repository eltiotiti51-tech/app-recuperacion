import Foundation
import HealthKit
import WatchKit

/// Mide el pulso 2 minutos. Usa una sesión de entrenamiento porque es la única forma de que el sensor lea seguido;
/// al terminar la descarta, así que no queda como entrenamiento.
@MainActor
final class Medidor: NSObject, ObservableObject {
    enum Fase: Equatable { case listo, midiendo, guardado(Int), falla(String) }

    static let duracion = 120.0
    @Published var fase = Fase.listo
    @Published var pulso: Int?
    @Published var quedan = Medidor.duracion

    private var sesion: HKWorkoutSession?
    private var armador: HKLiveWorkoutBuilder?
    private var lecturas: [(t: Date, v: Double)] = []
    private var inicio = Date()
    private var reloj: Timer?

    func empezar() {
        guard fase != .midiendo else { return }
        let c = HKWorkoutConfiguration()
        c.activityType = .mindAndBody
        c.locationType = .indoor
        do {
            let s = try HKWorkoutSession(healthStore: Salud.una.almacen, configuration: c), b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: Salud.una.almacen, workoutConfiguration: c)
            b.delegate = self
            s.delegate = self
            (sesion, armador, lecturas, pulso, quedan, inicio) = (s, b, [], nil, Medidor.duracion, Date())
            fase = .midiendo
            s.startActivity(with: inicio)
            b.beginCollection(withStart: inicio) { _, _ in }
            WKInterfaceDevice.current().play(.start)
            reloj = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in Task { @MainActor in self?.avanzar() } }
        } catch { fase = .falla("No se pudo partir. Revisa el permiso de Salud.") }
    }

    func cancelar() {
        parar()
        fase = .listo
    }

    private func avanzar() {
        guard fase == .midiendo else { return }
        quedan = max(0, Medidor.duracion - Date().timeIntervalSince(inicio))
        if quedan == 0 { terminar() }
    }

    private func terminar() {
        let fin = Date()
        // El primer minuto es para calmarse: cuenta la mediana del segundo.
        let v = lecturas.filter { $0.t.timeIntervalSince(inicio) >= 60 }.map(\.v).sorted()
        parar()
        guard v.count >= 4 else {
            fase = .falla("El reloj leyó muy poco. Ajústalo a la muñeca y prueba otra vez.")
            WKInterfaceDevice.current().play(.failure)
            return
        }
        let m = v.count % 2 == 1 ? v[v.count / 2] : (v[v.count / 2 - 1] + v[v.count / 2]) / 2
        Task {
            let ok = await Salud.una.guardarMedicion(m, desde: inicio.addingTimeInterval(60), hasta: fin)
            fase = ok ? .guardado(Int(m.rounded())) : .falla("No se pudo guardar. Revisa el permiso de Salud.")
            WKInterfaceDevice.current().play(ok ? .success : .failure)
        }
    }

    private func parar() {
        reloj?.invalidate()
        reloj = nil
        sesion?.end()
        armador?.discardWorkout()
        (sesion, armador) = (nil, nil)
    }

    fileprivate func llego(_ v: Double, _ t: Date) {
        guard fase == .midiendo, lecturas.last?.t != t else { return }
        lecturas.append((t, v))
        pulso = Int(v.rounded())
    }

    fileprivate func fallo() {
        guard fase == .midiendo else { return }
        parar()
        fase = .falla("Se cortó la medición. Prueba otra vez.")
    }

    #if DEBUG
    /// Para las capturas de prueba.
    func demo(_ f: Fase) { (fase, pulso, quedan) = (f, 58, 48) }
    #endif
}

extension Medidor: HKLiveWorkoutBuilderDelegate, HKWorkoutSessionDelegate {
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf tipos: Set<HKSampleType>) {
        guard tipos.contains(Salud.pulso), let e = b.statistics(for: Salud.pulso), let v = e.mostRecentQuantity()?.doubleValue(for: Salud.porMinuto) else { return }
        let t = e.mostRecentQuantityDateInterval()?.end ?? Date()
        Task { @MainActor in self.llego(v, t) }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo a: HKWorkoutSessionState, from b: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) { Task { @MainActor in self.fallo() } }
}
