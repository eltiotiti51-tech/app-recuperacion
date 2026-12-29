import Foundation
import HealthKit

/// Lo que se puede anotar desde el reloj.
enum Anotable: String, CaseIterable {
    case tazas, agua, tragos
    var tipo: HKQuantityType { HKQuantityType.quantityType(forIdentifier: self == .tragos ? .numberOfAlcoholicBeverages : self == .agua ? .dietaryWater : .dietaryCaffeine)! }
    var unidad: HKUnit { self == .tragos ? .count() : self == .agua ? .literUnit(with: .milli) : .gramUnit(with: .milli) }
    /// Una taza de 250 ml tiene cerca de 107 mg de cafeína.
    var porUno: Double { self == .tragos ? 1 : self == .agua ? 250 : 107 }
}

/// Guarda en Salud; el iPhone lo recibe solo y Zenit lo lee ahí.
final class Salud {
    static let una = Salud()
    let almacen = HKHealthStore()
    static let pulso = HKQuantityType.quantityType(forIdentifier: .heartRate)!
    static let energia = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!
    private static let reposo = HKQuantityType.quantityType(forIdentifier: .restingHeartRate)!
    private static let variabilidad = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!
    /// Registro en cero donde Zenit del iPhone adjunta el resumen del día.
    private static let puente = HKQuantityType.quantityType(forIdentifier: .dietaryChromium)!
    private static let sueno = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
    static let porMinuto = HKUnit.count().unitDivided(by: .minute())
    /// Con esta marca Zenit distingue la medición del pulso de todo el día.
    static let marca = "ZenitMedicion"

    func pedir() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        let q = Set<HKSampleType>([Salud.pulso, Salud.energia, HKObjectType.workoutType()] + Anotable.allCases.map(\.tipo))
        let leer = Set<HKObjectType>(q).union([Salud.reposo, Salud.variabilidad, Salud.sueno, Salud.puente])
        return await withCheckedContinuation { c in
            almacen.requestAuthorization(toShare: q, read: leer) { ok, _ in c.resume(returning: ok) }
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

    /// Borra lo último que se anotó hoy, sea lo que sea.
    func deshacer() async -> Bool {
        var q: [HKQuantitySample] = []
        for x in Anotable.allCases { q += await deHoy(x) }
        guard let m = q.max(by: { $0.startDate < $1.startDate }) else { return false }
        return await borrar(m)
    }

    /// El resumen que dejó hoy el iPhone y, si no está, lo que haya en Salud. Nada se estima.
    func manana() async -> Manana {
        let hoy = Calendar.current.startOfDay(for: Date()), desde = hoy.addingTimeInterval(-6 * 3600)
        var m = Manana()
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let dia = (c.year ?? 0) * 10000 + (c.month ?? 0) * 100 + (c.day ?? 0)
        let dejado: [HKQuantitySample] = await muestras(Salud.puente, hoy)
        if let x = dejado.last(where: { ($0.metadata?["ZenitDia"] as? Int) == dia })?.metadata {
            m = Manana(recuperacion: x["ZenitRecuperacion"] as? Int, sueno: x["ZenitSueno"] as? Int, hrv: x["ZenitHRV"] as? Int, pulso: x["ZenitPulso"] as? Int, dormir: x["ZenitDormir"] as? String)
            if m.recuperacion != nil || m.sueno != nil { return m }
        }
        let noche: [HKCategorySample] = await muestras(Salud.sueno, desde)
        // 1 es dormido; desde 3 son las fases que agregó watchOS 9.
        let tramos = noche.filter { $0.value == 1 || $0.value >= 3 }.map { ($0.startDate, $0.endDate) }.sorted { $0.0 < $1.0 }
        var total = 0.0, hasta = Date.distantPast
        for (a, b) in tramos where b > hasta { total += b.timeIntervalSince(max(a, hasta)); hasta = b }
        if total > 3600 { m.sueno = Int(total / 60) }
        let v: [HKQuantitySample] = await muestras(Salud.variabilidad, hoy)
        m.hrv = v.last.map { Int($0.quantity.doubleValue(for: .secondUnit(with: .milli)).rounded()) }
        let r: [HKQuantitySample] = await muestras(Salud.reposo, hoy)
        m.pulso = Historial.deHoy("pulso").map { Int($0.rounded()) } ?? r.last.map { Int($0.quantity.doubleValue(for: Salud.porMinuto).rounded()) }
        return m
    }

    private func muestras<T: HKSample>(_ t: HKSampleType, _ desde: Date) async -> [T] {
        await withCheckedContinuation { c in
            almacen.execute(HKSampleQuery(sampleType: t, predicate: HKQuery.predicateForSamples(withStart: desde, end: nil), limit: HKObjectQueryNoLimit, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]) { _, q, _ in
                c.resume(returning: (q as? [T]) ?? [])
            })
        }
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

/// Sueño en minutos, HRV en ms, pulso en reposo y la hora que conviene para dormir.
struct Manana: Equatable { var recuperacion: Int?, sueno: Int?, hrv: Int?, pulso: Int?, dormir: String? }
