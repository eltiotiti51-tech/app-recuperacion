import Foundation
import HealthKit

/// Pulso en vivo. Usa una sesión de entrenamiento porque es la única forma de que el sensor lea seguido;
/// al terminar una medición la descarta, así que no queda como entrenamiento. Pesas sí la guarda.
@MainActor
final class Pulsometro: NSObject, ObservableObject {
    @Published var pulso: Int?
    @Published var error: String?
    @Published var kcal = 0.0
    /// Avisa si el reloj cerró la sesión por su cuenta, por ejemplo al abrir Entreno.
    var alCortarse: (() -> Void)?
    private(set) var lecturas: [(t: Date, v: Double)] = []
    private var sesion: HKWorkoutSession?
    private var armador: HKLiveWorkoutBuilder?

    var midiendo: Bool { sesion != nil }

    func empezar(_ tipo: HKWorkoutActivityType = .mindAndBody) {
        guard sesion == nil else { return }
        (lecturas, pulso, error, kcal) = ([], nil, nil, 0)
        // El reloj permite una sola sesión a la vez.
        if Pesas.una.p !== self, Pesas.una.activa { error = "Termina Pesas antes de medir."; return }
        let c = HKWorkoutConfiguration()
        c.activityType = tipo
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
        let (s, b) = (sesion, armador)
        (sesion, armador) = (nil, nil)
        s?.end()
        b?.discardWorkout()
    }

    /// Termina y deja el entrenamiento en Salud.
    func guardar() async -> Bool {
        guard let s = sesion, let b = armador else { return false }
        (sesion, armador) = (nil, nil)
        s.end()
        guard await withCheckedContinuation({ c in b.endCollection(withEnd: Date()) { ok, _ in c.resume(returning: ok) } }) else { return false }
        return await withCheckedContinuation { c in b.finishWorkout { w, _ in c.resume(returning: w != nil) } }
    }

    /// Sigue con una sesión que quedó viva cuando el reloj cerró la app.
    func retomar(_ s: HKWorkoutSession) -> Date? {
        guard sesion == nil else { return nil }
        let b = s.associatedWorkoutBuilder()
        b.dataSource = HKLiveWorkoutDataSource(healthStore: Salud.una.almacen, workoutConfiguration: s.workoutConfiguration)
        b.delegate = self
        s.delegate = self
        (sesion, armador) = (s, b)
        return s.startDate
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

    fileprivate func gasto(_ v: Double) { if sesion != nil { kcal = v } }

    fileprivate func fallo() {
        guard sesion != nil else { return }
        if let f = alCortarse { f(); return }
        parar()
        error = "Se cortó la medición. Prueba otra vez."
    }
}

extension Pulsometro: HKLiveWorkoutBuilderDelegate, HKWorkoutSessionDelegate {
    nonisolated func workoutBuilder(_ b: HKLiveWorkoutBuilder, didCollectDataOf tipos: Set<HKSampleType>) {
        if tipos.contains(Salud.energia), let v = b.statistics(for: Salud.energia)?.sumQuantity()?.doubleValue(for: .kilocalorie()) { Task { @MainActor in self.gasto(v) } }
        guard tipos.contains(Salud.pulso), let e = b.statistics(for: Salud.pulso), let v = e.mostRecentQuantity()?.doubleValue(for: Salud.porMinuto) else { return }
        let t = e.mostRecentQuantityDateInterval()?.end ?? Date()
        Task { @MainActor in self.llego(v, t) }
    }
    nonisolated func workoutBuilderDidCollectEvent(_ b: HKLiveWorkoutBuilder) {}
    nonisolated func workoutSession(_ s: HKWorkoutSession, didChangeTo a: HKWorkoutSessionState, from b: HKWorkoutSessionState, date: Date) {
        if a == .ended { Task { @MainActor in self.fallo() } }
    }
    nonisolated func workoutSession(_ s: HKWorkoutSession, didFailWithError error: Error) { Task { @MainActor in self.fallo() } }
}
