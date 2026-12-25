import SwiftUI

/// Avisar que se está sin entrenar por un tiempo.
struct RecesoView: View {
    @EnvironmentObject var e: Estado
    @State private var motivo = ""
    @FocusState private var foco: Bool

    private var actual: Int? { e.registro.recesos?.lastIndex { $0.incluye(e.hoy) || $0.desde > e.hoy } }

    var body: some View {
        Form {
            Section {
                Toggle("Estoy en receso", isOn: Binding(get: { actual != nil }, set: cambiar))
                if let i = actual, let r = e.registro.recesos?[i] {
                    LabeledContent("Motivo") { TextField("Opcional", text: $motivo).multilineTextAlignment(.trailing).focused($foco).onSubmit(guardar) }
                    DatePicker("Desde", selection: fecha(r.desde) { d in editar(i) { $0.desde = d; if let h = $0.hasta, h < d { $0.hasta = d } } }, in: ...Date(), displayedComponents: .date)
                    Toggle("Sé cuándo termina", isOn: Binding(get: { r.hasta != nil }, set: { v in editar(i) { $0.hasta = v ? Cal.sumar(max(e.hoy, r.desde), 14) : nil } }))
                    if let h = r.hasta {
                        DatePicker("Último día", selection: fecha(h) { d in editar(i) { $0.hasta = d } }, in: Date(timeIntervalSince1970: Cal.inicio(max(e.hoy, r.desde)))..., displayedComponents: .date)
                    }
                }
            } footer: {
                Text("Mientras dure, Zenit no te pide entrenar ni te pone meta de esfuerzo. Cuando vuelvas, te compara con tus días activos apenas junte 5. No reemplaza lo que te indique tu médico o kinesiólogo.")
            }
            let antes = (e.registro.recesos ?? []).enumerated().filter { $0.offset != actual }
            if !antes.isEmpty {
                Section("Anteriores") {
                    ForEach(antes.reversed(), id: \.offset) { x in
                        LabeledContent(x.element.motivo.isEmpty ? "Receso" : x.element.motivo, value: "\(F.corto(x.element.desde)) a \(x.element.hasta.map(F.corto) ?? "hoy")")
                    }
                    .onDelete { q in
                        let i = q.map { antes.reversed()[$0].offset }
                        e.registro.recesos = e.registro.recesos?.enumerated().filter { !i.contains($0.offset) }.map(\.element)
                        e.recalcular()
                    }
                }
            }
        }
        .navigationTitle("Receso deportivo").navigationBarTitleDisplayMode(.inline)
        .onAppear { motivo = actual.flatMap { e.registro.recesos?[$0].motivo } ?? "" }
        .onChange(of: foco) { if !$0 { guardar() } }
        .onDisappear(perform: guardar)
    }

    private func cambiar(_ si: Bool) {
        if si {
            e.registro.recesos = (e.registro.recesos ?? []) + [Receso(desde: e.hoy)]
            motivo = ""
        } else if let i = actual, var q = e.registro.recesos {
            // Si empezó hoy, no hubo receso. Si no, terminó ayer.
            if q[i].desde >= e.hoy { q.remove(at: i) } else { q[i].hasta = Cal.sumar(e.hoy, -1) }
            e.registro.recesos = q
        }
        e.recalcular()
    }

    private func editar(_ i: Int, _ f: (inout Receso) -> Void) {
        guard var q = e.registro.recesos, q.indices.contains(i) else { return }
        f(&q[i])
        e.registro.recesos = q
        e.recalcular()
    }

    private func guardar() {
        guard let i = actual, e.registro.recesos?[i].motivo != motivo else { return }
        editar(i) { $0.motivo = String(motivo.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60)) }
    }

    private func fecha(_ d: Dia, _ poner: @escaping (Dia) -> Void) -> Binding<Date> {
        Binding(get: { Date(timeIntervalSince1970: Cal.inicio(d) + 43200) }, set: { poner(Cal.dia($0.timeIntervalSince1970)) })
    }
}

/// Lo que la persona quiere que la app sepa de ella.
struct SobreMiView: View {
    @EnvironmentObject var e: Estado
    @State private var texto = ""
    @State private var editando: Nota?
    @FocusState private var foco: Bool

    var body: some View {
        Form {
            Section {
                TextField("Por ejemplo: trabajo de noche los jueves", text: $texto, axis: .vertical).lineLimit(1...6).focused($foco)
                Button(editando == nil ? "Agregar nota" : "Guardar cambio", action: guardar).disabled(limpio.isEmpty)
                if editando != nil { Button("Cancelar", role: .cancel) { editando = nil; texto = ""; foco = false } }
            } footer: { Text("Lesiones, objetivos, horarios, remedios o lo que quieras tener a mano. No anotes claves ni números de documentos.") }
            let q = e.registro.notas ?? []
            if !q.isEmpty {
                Section("Tus notas") {
                    ForEach(q.reversed()) { n in
                        Button { editando = n; texto = n.texto; foco = true } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(n.texto).foregroundColor(.primary).frame(maxWidth: .infinity, alignment: .leading)
                                Text("\(F.corto(n.dia)) \(String(n.dia / 10000))").nota()
                            }
                        }
                    }
                    .onDelete { i in
                        let fuera = i.map { Array(q.reversed())[$0].id }
                        e.registro.notas = q.filter { !fuera.contains($0.id) }
                    }
                }
            }
            Section {
                Toggle("Que el coach las use", isOn: Binding(get: { e.registro.notasAlCoach ?? true }, set: { e.registro.notasAlCoach = $0 }))
            } footer: {
                Text("Las notas se guardan solo en este iPhone y en el respaldo que tú hagas. Si esto está encendido, viajan a Google cada vez que le preguntas algo al coach; con una clave gratis, Google puede revisarlas y usarlas para mejorar sus productos.")
            }
        }
        .navigationTitle("Sobre mí").navigationBarTitleDisplayMode(.inline)
    }

    private var limpio: String { texto.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func guardar() {
        var q = e.registro.notas ?? []
        if let n = editando, let i = q.firstIndex(where: { $0.id == n.id }) { q[i].texto = limpio; q[i].dia = e.hoy } else { q.append(Nota(dia: e.hoy, texto: limpio)) }
        e.registro.notas = q
        (editando, texto, foco) = (nil, "", false)
    }
}

/// Interruptores de los avisos.
struct AvisosSeccion: View {
    @EnvironmentObject var e: Estado
    @State private var bloqueado = false
    @AppStorage(Avisos.Tipo.respirar.clave) private var respirar = false
    @State private var elegida = UserDefaults.standard.object(forKey: Avisos.claveHora) as? Int

    /// Automática con la costumbre de despertar, o una hora fija.
    @ViewBuilder private var hora: some View {
        let costumbre = e.resultado?.habitualDespertar.map { (Int($0.rounded()) + 1080) % 1440 } ?? 600
        Toggle("Elegir la hora yo", isOn: Binding(get: { elegida != nil }, set: { fijar($0 ? costumbre : nil) }))
        if let m = elegida {
            DatePicker("Hora", selection: Binding(get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(m) * 60) }, set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                fijar((c.hour ?? 10) * 60 + (c.minute ?? 0))
            }), displayedComponents: .hourAndMinute)
        } else {
            LabeledContent("Hora automática", value: String(format: "%02d:%02d", costumbre / 60, costumbre % 60))
        }
    }

    private func fijar(_ m: Int?) {
        elegida = m
        UserDefaults.standard.set(m, forKey: Avisos.claveHora)
        Task { await Avisos.programar(e.resultado, e.registro) }
    }

    var body: some View {
        Section {
            ForEach(Avisos.Tipo.allCases) { t in
                Interruptor(t: t, bloqueado: $bloqueado)
                if t == .respirar, respirar { hora }
            }
            if bloqueado {
                Button("Permitir avisos en Ajustes del iPhone") { URL(string: UIApplication.openNotificationSettingsURLString).map { UIApplication.shared.open($0) } }
            }
        } header: { Text("Avisos") } footer: { Text("Con el iPhone bloqueado y el reloj puesto, también llegan al reloj.") }
    }

    private struct Interruptor: View {
        @EnvironmentObject var e: Estado
        let t: Avisos.Tipo
        @Binding var bloqueado: Bool
        @AppStorage private var si: Bool
        init(t: Avisos.Tipo, bloqueado: Binding<Bool>) {
            self.t = t
            _bloqueado = bloqueado
            _si = AppStorage(wrappedValue: false, t.clave)
        }
        var body: some View {
            Toggle(isOn: Binding(get: { si }, set: { v in
                si = v
                Task {
                    if v, !(await Avisos.pedir()) { si = false; bloqueado = true }
                    await Avisos.programar(e.resultado, e.registro)
                }
            })) { VStack(alignment: .leading, spacing: 2) { Text(t.nombre); Text(t.detalle).nota() } }
        }
    }
}
