import Foundation
import HealthKit

/// Lee Salud. Lo único que escribe es el resumen del día para la app del reloj.
struct Salud {
    private let almacen = HKHealthStore()

    static let cantidades: [HKQuantityTypeIdentifier] = [
        .heartRate, .heartRateVariabilitySDNN, .restingHeartRate, .respiratoryRate, .vo2Max,
        .distanceCycling, .distanceWalkingRunning, .stepCount, .activeEnergyBurned, .leanBodyMass, .bodyMass, .height,
        .numberOfAlcoholicBeverages, .dietaryCaffeine
    ]

    func pedirPermiso() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw Falla.sinSalud }
        var tipos: Set<HKObjectType> = [HKSeriesType.heartbeat(), HKObjectType.workoutType(), HKCategoryType(.sleepAnalysis), HKCategoryType(.mindfulSession)]
        Salud.cantidades.forEach { tipos.insert(HKQuantityType($0)) }
        if let n = HKObjectType.characteristicType(forIdentifier: .dateOfBirth) { tipos.insert(n) }
        try await almacen.requestAuthorization(toShare: [Salud.puente], read: tipos)
    }

    /// Las dos apps se instalan con cuentas distintas y no pueden hablarse: Salud es lo único que comparten.
    /// Va un registro de cromo en cero, que no suma nada, con el resumen adjunto.
    static let puente = HKQuantityType(.dietaryChromium)

    /// Deja un solo registro por día y lo cambia solo si cambió algo.
    func dejarParaReloj(_ d: ResumenDia, dormir: String?) async {
        guard HKHealthStore.isHealthDataAvailable(), almacen.authorizationStatus(for: Salud.puente) == .sharingAuthorized else { return }
        var m: [String: Any] = ["ZenitDia": d.dia]
        if let v = d.recuperacion { m["ZenitRecuperacion"] = Int(v.rounded()) }
        if let v = d.noche?.minutos { m["ZenitSueno"] = Int(v.rounded()) }
        if let v = d.hrv?.valor { m["ZenitHRV"] = Int(v.rounded()) }
        if let v = d.reposo?.valor ?? d.reposoPropio { m["ZenitPulso"] = Int(v.rounded()) }
        if let dormir { m["ZenitDormir"] = dormir }
        guard m.count > 1 else { return }
        let firma = m.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ";")
        guard UserDefaults.standard.string(forKey: "puente") != firma else { return }
        let ahora = Date()
        let nuevo = HKQuantitySample(type: Salud.puente, quantity: HKQuantity(unit: .gramUnit(with: .micro), doubleValue: 0), start: ahora, end: ahora, metadata: m)
        do {
            try await almacen.save(nuevo)
            UserDefaults.standard.set(firma, forKey: "puente")
            // Borra los anteriores, que solo pueden ser de esta app.
            let viejos = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForObjects(from: HKSource.default()), HKQuery.predicateForObjects(withMetadataKey: "ZenitDia"), NSPredicate(format: "%K < %@", HKPredicateKeyPathStartDate, ahora as NSDate)])
            _ = try? await almacen.deleteObjects(of: Salud.puente, predicate: viejos)
        } catch {}
    }

    static let diasReloj = 14

    /// Si una versión nueva lee algo que todavía no se ha preguntado.
    func faltaPreguntar() async -> Bool {
        let tipos = Set(Salud.cantidades.map { HKQuantityType($0) as HKObjectType })
        return (try? await almacen.statusForAuthorizationRequest(toShare: [Salud.puente], read: tipos)) == .shouldRequest
    }

    /// La app del reloj marca sus mediciones para distinguirlas del pulso de todo el día.
    private func mediciones(_ desde: Date) async throws -> [Muestra] {
        let p = NSCompoundPredicate(andPredicateWithSubpredicates: [HKQuery.predicateForSamples(withStart: desde, end: nil), HKQuery.predicateForObjects(withMetadataKey: "ZenitMedicion")])
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: p)], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await q.result(for: almacen).map { Muestra(t: $0.startDate.timeIntervalSince1970, v: $0.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))) }
    }

    enum Falla: LocalizedError {
        case sinSalud
        var errorDescription: String? { "Este dispositivo no tiene Salud." }
    }

    var nacimiento: Double? {
        (try? almacen.dateOfBirthComponents()).flatMap { Calendar.current.date(from: $0) }?.timeIntervalSince1970
    }

    func leer(dias: Int = 200) async throws -> Datos {
        let desde = Calendar.current.date(byAdding: .day, value: -dias, to: Date())!
        let porMinuto = HKUnit.count().unitDivided(by: .minute())
        async let pulso = muestras(.heartRate, porMinuto, desde)
        async let reposo = muestras(.restingHeartRate, porMinuto, nil)
        async let respiracion = muestras(.respiratoryRate, porMinuto, desde)
        async let vo2 = muestras(.vo2Max, HKUnit(from: "ml/kg*min"), nil)
        async let magra = muestras(.leanBodyMass, .gramUnit(with: .kilo), nil)
        async let peso = muestras(.bodyMass, .gramUnit(with: .kilo), nil)
        async let altura = muestras(.height, .meter(), nil)
        async let pasos = suma(.stepCount, .count(), desde, DateComponents(minute: 10))
        async let energia = suma(.activeEnergyBurned, .kilocalorie(), desde, DateComponents(day: 1))
        async let sueno = dormido(desde)
        async let entrenos = entrenamientos(desde)
        async let atencion = respirar(desde)
        async let hrv = variabilidad()
        // Lo que se anota o mide en el reloj. Sin estos permisos lo demás sigue funcionando.
        let dosSemanas = Calendar.current.date(byAdding: .day, value: -Salud.diasReloj, to: Date())!
        async let tragos = try? muestras(.numberOfAlcoholicBeverages, .count(), dosSemanas)
        async let cafeina = try? muestras(.dietaryCaffeine, .gramUnit(with: .milli), dosSemanas)
        async let medidas = try? mediciones(desde)

        var d = Datos()
        d.pulso = try await pulso
        d.reposo = try await reposo
        d.respiracion = try await respiracion
        d.vo2 = try await vo2
        d.masaMagra = try await magra
        d.peso = try await peso
        d.altura = try await altura.last?.v
        d.pasos = try await pasos
        d.energia = try await energia
        d.sueno = try await sueno
        d.entrenos = try await entrenos
        d.hrv = try await hrv
        d.atencion = await atencion
        d.tragos = await tragos ?? []
        d.cafeina = await cafeina ?? []
        d.medidas = await medidas ?? []
        d.ordenar()
        return d
    }

    /// Solo lo que hace falta para mirar entrenamientos antiguos.
    func leerAntiguo(dias: Int = 735) async throws -> Datos {
        let desde = Calendar.current.date(byAdding: .day, value: -dias, to: Date())!, porMinuto = HKUnit.count().unitDivided(by: .minute())
        async let pulso = muestras(.heartRate, porMinuto, desde)
        async let reposo = muestras(.restingHeartRate, porMinuto, nil)
        async let entrenos = entrenamientos(desde)
        var d = Datos()
        d.pulso = try await pulso
        d.reposo = try await reposo
        d.entrenos = try await entrenos
        d.ordenar()
        return d
    }

    func pulso(_ a: Double, _ b: Double) async throws -> [Muestra] {
        let q = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: HKQuery.predicateForSamples(withStart: Date(timeIntervalSince1970: a), end: Date(timeIntervalSince1970: b)))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        return try await q.result(for: almacen).map { Muestra(t: $0.startDate.timeIntervalSince1970, v: $0.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))) }
    }

    private func muestras(_ id: HKQuantityTypeIdentifier, _ unidad: HKUnit, _ desde: Date?) async throws -> [Muestra] {
        let p = desde.map { HKQuery.predicateForSamples(withStart: $0, end: nil) }
        let q = HKSampleQueryDescriptor(predicates: [.quantitySample(type: HKQuantityType(id), predicate: p)],
                                        sortDescriptors: [SortDescriptor(\.startDate)])
        return try await q.result(for: almacen).map { Muestra(t: $0.startDate.timeIntervalSince1970, v: $0.quantity.doubleValue(for: unidad)) }
    }

    /// Suma por tramos, sin contar dos veces lo que midieron el iPhone y el Watch.
    private func suma(_ id: HKQuantityTypeIdentifier, _ unidad: HKUnit, _ desde: Date, _ cada: DateComponents) async throws -> [Tramo] {
        let q = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: desde, end: nil)),
            options: .cumulativeSum, anchorDate: Calendar.current.startOfDay(for: desde), intervalComponents: cada)
        return try await q.result(for: almacen).statistics().compactMap { s in
            guard let v = s.sumQuantity()?.doubleValue(for: unidad), v > 0 else { return nil }
            return Tramo(a: s.startDate.timeIntervalSince1970, b: s.endDate.timeIntervalSince1970 - 1, v: v)
        }
    }

    private func dormido(_ desde: Date) async throws -> [Tramo] {
        let q = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: HKQuery.predicateForSamples(withStart: desde, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let valores = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        return try await q.result(for: almacen).filter { valores.contains($0.value) }
            .map { Tramo(a: $0.startDate.timeIntervalSince1970, b: $0.endDate.timeIntervalSince1970, v: 1) }
    }

    /// Sin este permiso todo lo demás sigue funcionando.
    private func respirar(_ desde: Date) async -> [Tramo] {
        let q = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.mindfulSession), predicate: HKQuery.predicateForSamples(withStart: desde, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        return ((try? await q.result(for: almacen)) ?? []).map { Tramo(a: $0.startDate.timeIntervalSince1970, b: $0.endDate.timeIntervalSince1970, v: 1) }
    }

    private func entrenamientos(_ desde: Date) async throws -> [Entreno] {
        let q = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForSamples(withStart: desde, end: nil))],
                                        sortDescriptors: [SortDescriptor(\.startDate)])
        return try await q.result(for: almacen).map { w in
            let (n, f) = Salud.nombre(w.workoutActivityType)
            let b = w.endDate.timeIntervalSince1970
            let eventos = (w.workoutEvents ?? []).compactMap { e -> (t: Double, pausa: Bool)? in
                switch e.type {
                case .pause, .motionPaused: return (e.dateInterval.start.timeIntervalSince1970, true)
                case .resume, .motionResumed: return (e.dateInterval.start.timeIntervalSince1970, false)
                default: return nil
                }
            }
            let fin = Entrenos.fin(b, eventos: eventos)
            let metros = [HKQuantityTypeIdentifier.distanceCycling, .distanceWalkingRunning].compactMap { id in
                w.statistics(for: HKQuantityType(id))?.sumQuantity()?.doubleValue(for: .meter())
            }.max()
            return Entreno(a: w.startDate.timeIntervalSince1970, b: fin, nombre: n, fuerza: f, km: metros.flatMap { $0 >= 100 ? $0 / 1000 : nil },
                           origen: Salud.origen(w.sourceRevision), abierto: fin < b ? true : nil)
        }
    }

    /// El nombre del reloj suele llevar el de su dueño, por eso no se usa tal cual.
    private static func origen(_ s: HKSourceRevision) -> String {
        s.productType?.hasPrefix("Watch") == true ? "Apple Watch" : s.source.name
    }

    private static func nombre(_ t: HKWorkoutActivityType) -> (String, Bool) {
        switch t {
        case .traditionalStrengthTraining, .functionalStrengthTraining: return ("Fuerza", true)
        case .coreTraining: return ("Core", true)
        case .cycling: return ("Bicicleta", false)
        case .running: return ("Carrera", false)
        case .walking: return ("Caminata", false)
        case .hiking: return ("Senderismo", false)
        case .swimming: return ("Natación", false)
        case .snowboarding: return ("Snowboard", false)
        case .elliptical: return ("Elíptica", false)
        case .rowing: return ("Remo", false)
        case .highIntensityIntervalTraining: return ("Intervalos", false)
        case .soccer: return ("Fútbol", false)
        case .yoga: return ("Yoga", false)
        default: return ("Entrenamiento", false)
        }
    }

    // MARK: HRV

    private func variabilidad() async throws -> [LecturaHRV] {
        var r = try await muestras(.heartRateVariabilitySDNN, .secondUnit(with: .milli), nil)
            .map { LecturaHRV(t: $0.t, sdnn: $0.v, rmssd: nil) }
        let q = HKSampleQueryDescriptor(predicates: [.sample(type: HKSeriesType.heartbeat())],
                                        sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 400)
        guard let series = try? await q.result(for: almacen).compactMap({ $0 as? HKHeartbeatSeriesSample }) else { return r }
        // Cada serie se lee una vez y el resultado queda guardado.
        var guardado = Archivo.leer([String: Double].self, "latidos.json") ?? [:]
        var nuevos = false
        for s in series {
            let k = s.uuid.uuidString
            if guardado[k] == nil {
                guardado[k] = await rmssd(s) ?? 0
                nuevos = true
            }
            guard let v = guardado[k], v > 0 else { continue }
            let t = s.startDate.timeIntervalSince1970
            let i = r.desde(t - 90) { $0.t }
            if let j = (i..<min(r.count, i + 4)).min(by: { abs(r[$0].t - t) < abs(r[$1].t - t) }), abs(r[j].t - t) < 90 { r[j].rmssd = v }
        }
        if nuevos { Archivo.guardar(guardado, "latidos.json") }
        return r
    }

    private func rmssd(_ s: HKHeartbeatSeriesSample) async -> Double? {
        var t: [Double] = [], c: [Bool] = []
        do {
            for try await l in HKHeartbeatSeriesQueryDescriptor(s).results(for: almacen) {
                t.append(l.timeIntervalSinceStart)
                c.append(l.precededByGap)
            }
        } catch { return nil }
        return RMSSD.calcular(t, cortes: c)
    }
}
