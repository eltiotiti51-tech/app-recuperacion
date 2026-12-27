import Foundation
import HealthKit

/// Pulso en vivo. Usa una sesión de entrenamiento porque es la única forma de que el sensor lea seguido;
/// al terminar la descarta, así que no queda como entrenamiento.
@MainActor
final class Pulsometro: NSObject, ObservableObject {
    @Published var pulso: Int?
    @Published var error: String?
    private(set) var lecturas: [(t: Date, v: Double)] = []
    private var sesion: HKWorkoutSession?
    private var armador: HKLiveWorkoutBuilder?

    func empezar() {
        guard sesion == nil else { return }
        (lecturas, pulso, error) = ([], nil, nil)
        let c = HKWorkoutConfiguration()
        c.activityType = .mindAndBody
        c.locationType = .indoor
        do {
            let s = try HKWorkoutSession(healthStore: Salud.una.almacen, configuration: c), b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: Salud.una.almacen, workoutConfiguration: c)
            b.delegate = self
            s.delegate = self
            (sesion, armador) = (s, b)
            let ahora = Date()
            s.startActivity(with: ahora)
            b.beginCollection(withStart: ahora) { _, _ in }
        } catch { self.error = "No se pudo partir. Revisa el permiso de Salud." }
    }

    func parar() {
        sesion?.end()
        armador?.discardWorkout()
        (sesion, armador) = (nil, nil)
    }

    /// Mediana entre dos momentos. Nula si el reloj leyó muy poco.
    func mediana(desde a: Date, hasta b: Date, minimo: Int) -> Double? {
        let v = lecturas.filter { $0.t >= a && $0.t <= b }.map(\.v)
        return v.count >= minimo ? Historial.mediana(v) : nil
    }

    fileprivate func llego(_ v: Double, _ t: Date) {
        guard sesion != nil, lecturas.last?.t != t else { return }
        lecturas.append((t, v))
        pulso = Int(v.rounded())
    }

    fileprivate func fallo() {
        guard sesion != nil else { return }
        parar()
        error = "Se cortó la medición. Prueba otra vez."
    }
}

extension Pulsometro: HKLiveWorkoutBuilderDelegate, HKWorkoutSessionDelegate {
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf tipos: Set<HKSampleType>) {
        guard tipos.contains(Salud.pulso), let e = b.statistics(for: Salud.pulso), let v = e.mostRecentQuantity()?.doubleValue(for: Salud.porMinuto) else { return }
        let t = e.mostRecentQuantityDateInterval()?.end ?? Date()
        Task { @MainActor in self.llego(v, t) }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo a: HKWorkoutSessionState, from b: HKWorkoutSessionState, date: Date) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) { Task { @MainActor in self.fallo() } }
}
