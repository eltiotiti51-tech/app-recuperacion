import Foundation
import HealthKit

/// Lo que se puede anotar desde el reloj.
enum Anotable: String, CaseIterable {
    case tragos, tazas
    var nombre: String { self == .tragos ? "Tragos" : "Café" }
    var tipo: HKQuantityType { HKQuantityType.quantityType(forIdentifier: self == .tragos ? .numberOfAlcoholicBeverages : .dietaryCaffeine)! }
    var unidad: HKUnit { self == .tragos ? .count() : .gramUnit(with: .milli) }
    /// Una taza de 250 ml tiene cerca de 107 mg de cafeína.
    var porUno: Double { self == .tragos ? 1 : 107 }
}

/// Guarda en Salud; el iPhone lo recibe solo y Zenit lo lee ahí.
final class Salud {
    static let una = Salud()
    let almacen = HKHealthStore()
    static let pulso = HKQuantityType.quantityType(forIdentifier: .heartRate)!
    static let porMinuto = HKUnit.count().unitDivided(by: .minute())
    /// Con esta marca Zenit distingue la medición del pulso de todo el día.
    static let marca = "ZenitMedicion"

    func pedir() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        let q: Set<HKSampleType> = [Salud.pulso, Anotable.tragos.tipo, Anotable.tazas.tipo, HKObjectType.workoutType()]
        return await withCheckedContinuation { c in
            almacen.requestAuthorization(toShare: q, read: q) { ok, _ in c.resume(returning: ok) }
        }
    }

    /// El día parte a las 05:00, para que lo de la madrugada quede en la noche anterior.
    static var inicioDelDia: Date {
        Calendar.current.startOfDay(for: Date().addingTimeInterval(-5 * 3600)).addingTimeInterval(5 * 3600)
    }

    func deHoy(_ x: Anotable) async -> [HKQuantitySample] {
        await leer(x.tipo, HKQuery.predicateForSamples(withStart: Salud.inicioDelDia, end: nil))
    }

    func medicionDeHoy() async -> HKQuantitySample? {
        let p = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForSamples(withStart: Salud.inicioDelDia, end: nil), HKQuery.predicateForObjects(withMetadataKey: Salud.marca)])
        return await leer(Salud.pulso, p).first
    }

    /// Solo lo que guardó esta app.
    private func leer(_ t: HKQuantityType, _ p: NSPredicate) async -> [HKQuantitySample] {
        let mias = NSCompoundPredicate(andPredicateWithSubpredicates: [p, HKQuery.predicateForObjects(from: HKSource.default())])
        return await withCheckedContinuation { c in
            almacen.execute(HKSampleQuery(sampleType: t, predicate: mias, limit: HKObjectQueryNoLimit, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, q, _ in
                c.resume(returning: (q as? [HKQuantitySample]) ?? [])
            })
        }
    }

    func cuantos(_ x: Anotable, _ q: [HKQuantitySample]) -> Int {
        q.reduce(0) { $0 + Int(($1.quantity.doubleValue(for: x.unidad) / x.porUno).rounded()) }
    }

    /// Deja el total de hoy en `n`. Para bajar borra lo último que se guardó.
    func dejar(_ x: Anotable, en n: Int) async -> Bool {
        let q = await deHoy(x)
        var total = cuantos(x, q)
        for m in q where total > n {
            guard await borrar(m) else { return false }
            total -= cuantos(x, [m])
        }
        guard total < n else { return true }
        let ahora = Date()
        return await guardar(HKQuantitySample(type: x.tipo, quantity: HKQuantity(unit: x.unidad, doubleValue: Double(n - total) * x.porUno), start: ahora, end: ahora))
    }

    func guardarMedicion(_ v: Double, desde: Date, hasta: Date) async -> Bool {
        await guardar(HKQuantitySample(type: Salud.pulso, quantity: HKQuantity(unit: Salud.porMinuto, doubleValue: v), start: desde, end: hasta,
                                       metadata: [Salud.marca: 1, HKMetadataKeyHeartRateMotionContext: HKHeartRateMotionContext.sedentary.rawValue]))
    }

    private func guardar(_ m: HKSample) async -> Bool {
        await withCheckedContinuation { c in almacen.save(m) { ok, _ in c.resume(returning: ok) } }
    }

    private func borrar(_ m: HKSample) async -> Bool {
        await withCheckedContinuation { c in almacen.delete(m) { ok, _ in c.resume(returning: ok) } }
    }
}
