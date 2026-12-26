import SwiftUI
import UniformTypeIdentifiers

struct AjustesView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("modelo") private var modelo = Gemini.modeloInicial
    @State private var clave = Llavero.gemini != nil
    @State private var csv = false
    @State private var respaldo = false
    private let firma = Firma.leer()

    var body: some View {
        Form {
            Section { NavigationLink("Cómo se ven tus datos", value: Ruta.vistas); NavigationLink("Widgets", value: Ruta.widgets); NavigationLink("Qué datos llegaron hoy", value: Ruta.datos) }
            Section("Tú") {
                NavigationLink(value: Ruta.receso) { LabeledContent("Receso deportivo", value: e.registro.receso(e.hoy) == nil ? "No" : "Sí") }
                NavigationLink(value: Ruta.sobreMi) { LabeledContent("Sobre mí", value: (e.registro.notas ?? []).isEmpty ? "" : "\(e.registro.notas!.count)") }
            }
            Section("Diario") { NavigationLink("Hábitos y recordatorios", value: Ruta.habitos) }
            AvisosSeccion()
            Section("Tus datos") {
                DatePicker("Fecha de nacimiento", selection: Binding(
                    get: { Date(timeIntervalSince1970: e.registro.nacimiento ?? Date().timeIntervalSince1970 - 25 * 31556952) },
                    set: { e.registro.nacimiento = $0.timeIntervalSince1970; e.recalcular() }), in: ...Date(), displayedComponents: .date)
                Stepper(value: Binding(get: { e.registro.pulsoMaximo ?? Int(e.resultado?.pulsoMaximo ?? 190) }, set: { e.registro.pulsoMaximo = $0; e.recalcular() }), in: 150...220) {
                    VStack(alignment: .leading) {
                        Text("Pulso máximo: \(e.registro.pulsoMaximo ?? Int((e.resultado?.pulsoMaximo ?? 190).rounded()))")
                        Text(e.registro.pulsoMaximo == nil ? "Automático" : "Puesto por ti").nota()
                    }
                }
                if e.registro.pulsoMaximo != nil { Button("Volver a automático") { e.registro.pulsoMaximo = nil; e.recalcular() } }
                Button("Volver a pedir permisos de Salud") { Task { await e.conectar() } }
            }
            Section {
                Button("Cargar archivo CSV") { csv = true }
                if let u = e.sesiones.last { LabeledContent("Entrenamientos", value: "\(e.sesiones.count), último el \(F.corto(Cal.dia(u.a)))") }
                if !e.dudas.isEmpty { NavigationLink("Revisar mancuernas (\(e.dudas.count))", value: Ruta.mancuernas) }
                let raras = e.sesiones.flatMap { s in s.series.filter(\.rara).map { (s, $0) } }
                if !raras.isEmpty {
                    DisclosureGroup("Series para revisar en Hevy (\(raras.count))") {
                        ForEach(Array(raras.enumerated()), id: \.offset) { _, x in
                            VStack(alignment: .leading) { Text(x.1.ejercicio).font(.subheadline); Text("\(F.corto(Cal.dia(x.0.a))): \(F.n(x.1.peso ?? 0, 1)) kg, \(F.n(x.1.reps)) repeticiones").nota() }
                        }
                    }
                }
            } header: { Text("Hevy") } footer: { Text("También puedes exportar desde Hevy y elegir esta app en la hoja de compartir. El archivo nuevo reemplaza al anterior.") }
            Section {
                if clave { Button("Borrar la clave de Gemini", role: .destructive) { Llavero.gemini = nil; clave = false } } else { Text("Pon tu clave en la pestaña Coach.").foregroundColor(.sub) }
                TextField("Modelo", text: $modelo).textInputAutocapitalization(.never).autocorrectionDisabled()
            } header: { Text("Coach") }
            DomoSeccion()
            Section {
                if let u = e.respaldo() { ShareLink("Guardar respaldo", item: u) }
                Button("Cargar respaldo") { respaldo = true }
            } header: { Text("Respaldo") } footer: { Text("Incluye tu diario, metas, recesos, notas sobre ti y correcciones. Tus datos de Salud siguen en Salud.") }
            Section {
                if let v = firma.vence { LabeledContent("La app vence", value: F.largo(Cal.dia(v.timeIntervalSince1970)) + ", " + F.hora(v.timeIntervalSince1970)) }
                LabeledContent("Permiso de Salud", value: firma.estado == .conSalud ? "Incluido" : firma.estado == .sinSalud ? "No incluido" : "No se pudo leer")
                LabeledContent("Versión", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
            } header: { Text("Instalación") } footer: { Text("Antes de que venza, instálala encima. No la borres: perderías el diario si no tienes respaldo.") }
        }
        .modifier(AlFinal())
        .navigationTitle("Ajustes").navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $csv, allowedContentTypes: [.commaSeparatedText, .plainText]) { if case .success(let u) = $0 { e.importar(u) } }
        .background(Color.clear.fileImporter(isPresented: $respaldo, allowedContentTypes: [.json]) { if case .success(let u) = $0 { e.restaurar(u) } })
    }
}

struct MancuernasView: View {
    @EnvironmentObject var e: Estado
    var body: some View {
        List {
            Section {
                ForEach(e.dudas) { d in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(d.ejercicio).font(.callout.weight(.semibold))
                        Text("\(F.corto(Cal.dia(d.fecha))) \(Cal.dia(d.fecha) / 10000): \(F.n(d.peso, 1)) kg. Ahora sueles usar \(F.n(d.habitual, 1)).").nota()
                        HStack {
                            Button("Era una sola") { e.registro.mancuernas[d.id] = true; e.recalcular() }.buttonStyle(.borderedProminent)
                            Button("Eran las dos") { e.registro.mancuernas[d.id] = false; e.recalcular() }.buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } footer: { Text(e.dudas.isEmpty ? "No queda nada por revisar." : "Estos pesos son cerca de la mitad de lo habitual. Si anotaste una sola mancuerna, se cuentan las dos.") }
        }
        .navigationTitle("Mancuernas").navigationBarTitleDisplayMode(.inline)
    }
}

/// Para las capturas de prueba: muestra el final de la lista.
private struct AlFinal: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *), ProcessInfo.processInfo.arguments.contains("-abajo") { content.defaultScrollAnchor(.bottom) } else { content }
    }
}
