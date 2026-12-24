import SwiftUI

struct PruebaView: View {
    @StateObject private var salud = Salud()
    private let firma = Firma.leer()

    var body: some View {
        NavigationStack {
            List {
                Section("Permiso de Salud en la firma") {
                    switch firma.estado {
                    case .conSalud:
                        Label("Apple lo entregó", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .sinSalud:
                        Label("No viene en la firma", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                    case .desconocido:
                        Label("No se pudo leer la firma", systemImage: "questionmark.circle.fill").foregroundStyle(.orange)
                    }
                    if let emitido = firma.emitido {
                        LabeledContent("Firmada", value: emitido.formatted(date: .abbreviated, time: .shortened))
                    }
                    if let vence = firma.vence {
                        LabeledContent("Vence", value: vence.formatted(date: .abbreviated, time: .shortened))
                    }
                }

                Section {
                    Button {
                        Task { await salud.pedirYLeer() }
                    } label: {
                        HStack {
                            Text("Conectar con Salud")
                            Spacer()
                            if salud.cargando { ProgressView() }
                        }
                    }
                    .disabled(salud.cargando)
                    if let error = salud.error {
                        Text(error).foregroundStyle(.red).textSelection(.enabled)
                    }
                }

                if !salud.lecturas.isEmpty {
                    Section("Último dato de cada tipo") {
                        ForEach(salud.lecturas) { lectura in
                            VStack(alignment: .leading, spacing: 2) {
                                LabeledContent(lectura.nombre, value: lectura.valor)
                                Text(detalle(lectura)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Prueba Salud")
        }
    }

    private func detalle(_ lectura: Lectura) -> String {
        guard let fecha = lectura.fecha else { return lectura.origen }
        return fecha.formatted(date: .abbreviated, time: .shortened) + " · " + lectura.origen
    }
}
