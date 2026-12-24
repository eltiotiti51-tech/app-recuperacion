import Foundation
import HealthKit

struct Lectura: Identifiable {
    let id = UUID()
    let nombre: String
    let valor: String
    let fecha: Date?
    let origen: String
}

@MainActor
final class Salud: ObservableObject {
    @Published var lecturas: [Lectura] = []
    @Published var error: String?
    @Published var cargando = false

    private let almacen = HKHealthStore()

    private struct Dato {
        let nombre: String
        let id: HKQuantityTypeIdentifier
        let unidad: HKUnit
        let sufijo: String
        let decimales: Int
    }

    private let datos: [Dato] = {
        let porMinuto = HKUnit.count().unitDivided(by: .minute())
        return [
            Dato(nombre: "Variabilidad (HRV)", id: .heartRateVariabilitySDNN, unidad: .secondUnit(with: .milli), sufijo: "ms", decimales: 0),
            Dato(nombre: "Pulso", id: .heartRate, unidad: porMinuto, sufijo: "lpm", decimales: 0),
            Dato(nombre: "Pulso en reposo", id: .restingHeartRate, unidad: porMinuto, sufijo: "lpm", decimales: 0),
            Dato(nombre: "Respiración", id: .respiratoryRate, unidad: porMinuto, sufijo: "rpm", decimales: 1),
            Dato(nombre: "VO₂ máx.", id: .vo2Max, unidad: HKUnit(from: "ml/kg*min"), sufijo: "ml/kg/min", decimales: 1),
            Dato(nombre: "Pasos (último registro)", id: .stepCount, unidad: .count(), sufijo: "pasos", decimales: 0)
        ]
    }()

    func pedirYLeer() async {
        cargando = true
        error = nil
        defer { cargando = false }

        guard HKHealthStore.isHealthDataAvailable() else {
            error = "Este dispositivo no tiene Salud."
            return
        }
        var tipos: Set<HKObjectType> = [HKSeriesType.heartbeat(), HKObjectType.workoutType()]
        for dato in datos { tipos.insert(HKQuantityType(dato.id)) }
        tipos.insert(HKCategoryType(.sleepAnalysis))

        do {
            try await almacen.requestAuthorization(toShare: [], read: tipos)
        } catch {
            self.error = error.localizedDescription
            return
        }

        var resultado: [Lectura] = []
        for dato in datos {
            resultado.append(await ultima(dato))
        }
        resultado.append(await latidos())
        lecturas = resultado
    }

    private func ultima(_ dato: Dato) async -> Lectura {
        let consulta = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(dato.id))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1)
        do {
            guard let muestra = try await consulta.result(for: almacen).first else {
                return Lectura(nombre: dato.nombre, valor: "Sin datos", fecha: nil, origen: "")
            }
            let numero = muestra.quantity.doubleValue(for: dato.unidad)
            let texto = numero.formatted(.number.precision(.fractionLength(dato.decimales)))
            return Lectura(nombre: dato.nombre, valor: "\(texto) \(dato.sufijo)",
                           fecha: muestra.endDate, origen: muestra.sourceRevision.source.name)
        } catch {
            return Lectura(nombre: dato.nombre, valor: "Error", fecha: nil, origen: error.localizedDescription)
        }
    }

    /// Series de latidos: sin ellas no se puede calcular RMSSD.
    private func latidos() async -> Lectura {
        let consulta = HKSampleQueryDescriptor(
            predicates: [.sample(type: HKSeriesType.heartbeat())],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1)
        do {
            guard let serie = try await consulta.result(for: almacen).first as? HKHeartbeatSeriesSample else {
                return Lectura(nombre: "Latidos uno a uno", valor: "Sin datos", fecha: nil, origen: "")
            }
            return Lectura(nombre: "Latidos uno a uno", valor: "\(serie.count) latidos",
                           fecha: serie.endDate, origen: serie.sourceRevision.source.name)
        } catch {
            return Lectura(nombre: "Latidos uno a uno", valor: "Error", fecha: nil, origen: error.localizedDescription)
        }
    }
}
