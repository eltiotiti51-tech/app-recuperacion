import Foundation
import HealthKit

/// Lo que se puede anotar desde el reloj.
enum Anotable: String, CaseIterable {
    case tragos, tazas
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

    /// Suma uno, con la hora de ahora.
    func sumar(_ x: Anotable) async -> Bool {
        let ahora = Date()
        return await guardar(HKQuantitySample(type: x.tipo, quantity: HKQuantity(unit: x.unidad, doubleValue: x.porUno), start: ahora, end: ahora))
    }

    /// Borra lo último que se anotó hoy, sea trago o café.
    func deshacer() async -> Bool {
        let q = await deHoy(.tragos) + (await deHoy(.tazas))
        guard let m = q.max(by: { $0.startDate < $1.startDate }) else { return false }
        return await borrar(m)
    }

    /// Lo último que midió el reloj en estos segundos, con cualquier aplicación.
    func ultimoPulso(segundos: Double) async -> Double? {
        await withCheckedContinuation { c in
            let p = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-segundos), end: nil)
            almacen.execute(HKSampleQuery(sampleType: Salud.pulso, predicate: p, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]) { _, q, _ in
                c.resume(returning: (q?.first as? HKQuantitySample)?.quantity.doubleValue(for: Salud.porMinuto))
            })
        }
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
