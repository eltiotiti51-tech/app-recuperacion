import SwiftUI

struct DiarioView: View {
    @EnvironmentObject var e: Estado
    @State private var seccion = ProcessInfo.processInfo.arguments.contains("diario-impacto") ? 1 : ProcessInfo.processInfo.arguments.contains("diario-metas") ? 2 : 0
    @State private var atras = 0
    @State private var editando: String?

    private var dia: Dia { Cal.sumar(e.hoy, -atras) }
    private var h: Habitos { e.registro.habitos[dia] ?? Habitos() }

    var body: some View {
        Pantalla(t: "Diario", sub: seccion == 0 ? F.largo(dia) : F.largo(e.hoy)) {
            Picker("Sección", selection: $seccion) { Text("Hoy").tag(0); Text("Impacto").tag(1); Text("Metas").tag(2) }.pickerStyle(.segmented)
            switch seccion {
            case 0: hoy
            case 1: impacto
            default: metas
            }
        }
    }

    private var hoy: some View {
        Group {
            HStack {
                Text(e.registro.completo(dia) ? "Diario completo." : "Anotaste \(e.registro.anotados(dia)) de \(e.registro.porAnotar.count) hábitos.").font(.callout)
                Spacer()
                Button { atras += 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.disabled(atras >= 13).accessibilityLabel("Día anterior")
                Text(atras == 0 ? "Hoy" : atras == 1 ? "Ayer" : F.corto(dia)).font(.subheadline.weight(.semibold)).frame(minWidth: 48)
                Button { atras -= 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }.disabled(atras == 0).accessibilityLabel("Día siguiente")
            }
            .padding(.leading, 4)
            if e.registro.seguidos.isEmpty {
                Vacio(icono: "book.closed", t: "No sigues ningún hábito", d: "Enciende los que quieras en Hábitos y recordatorios.", c: .rec)
            }
            VStack(spacing: 0) {
                ForEach(e.registro.seguidos) { x in fila(x, ultima: x == e.registro.seguidos.last) }
            }
            .lista()
            NavigationLink(value: Ruta.habitos) { Enlace(icono: "slider.horizontal.3", c: .coach, t: "Hábitos y recordatorios", d: "Elige cuáles sigues y a qué hora avisar") }.buttonStyle(.plain).lista()
            if e.registro.seguidos.contains(.alcohol) { Text("El alcohol lo anotas solo cuando tomas. Si no anotas nada, Zenit cuenta que no tomaste.").nota().padding(.horizontal, 4) }
            Text("El impacto aparece cuando hay al menos \(Diario.minimo) días con el hábito y \(Diario.minimo) sin él.").nota().padding(.horizontal, 4)
        }
    }

    @ViewBuilder private func fila(_ x: Habito, ultima: Bool) -> some View {
        switch x {
        case .alcohol: tragos(ultima)
        case .salida: EmptyView()
        case .cafeina: cafe(ultima)
        case .pantalla: cuenta(x, \.pantalla, 15, ultima)
        case .creatina: siNo(x, \.creatina, ultima)
        case .suplementos: siNo(x, \.suplementos, ultima)
        }
    }

    private func poner<T>(_ k: WritableKeyPath<Habitos, T?>, _ v: T?) {
        var x = h
        x[keyPath: k] = v
        guardar(x)
    }

    private func guardar(_ x: Habitos) {
        e.registro.habitos[dia] = x
        if !e.demo, dia == e.hoy { Task { await Avisos.programar(e.resultado, e.registro) } }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func etiqueta(_ x: Habito) -> some View {
        HStack(spacing: 10) {
            x.insignia
            VStack(alignment: .leading) { Text(x.nombre).font(.callout.weight(.semibold)); Text(x.detalle).nota() }
            Spacer(minLength: 0)
        }
    }

    private func siNo(_ x: Habito, _ k: WritableKeyPath<Habitos, Bool?>, _ ultima: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                etiqueta(x)
                HStack(spacing: 0) {
                    ForEach([false, true], id: \.self) { v in
                        let on = h[keyPath: k] == v
                        Button(v ? "Sí" : "No") { poner(k, on ? nil : v) }
                            .font(.callout.weight(.semibold)).foregroundColor(on && v ? .sobre : .primary).frame(width: 46, height: 44)
                            .background(on ? (v ? Color.coach : .segmento) : .clear, in: Capsule())
                            .accessibilityLabel("\(x.nombre): \(v ? "sí" : "no")").accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(2).background(Color.pista, in: Capsule())
            }
            .padding(.vertical, 12)
            if !ultima { Raya() }
        }
    }

    private func cuenta(_ x: Habito, _ k: WritableKeyPath<Habitos, Int?>, _ paso: Int, _ ultima: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                etiqueta(x)
                HStack(spacing: 0) {
                    let v = h[keyPath: k]
                    Button { poner(k, max(0, (v ?? 0) - paso)) } label: { Image(systemName: "minus").frame(width: 40, height: 44) }.accessibilityLabel("Menos \(x.nombre.lowercased())")
                    Text(v.map(String.init) ?? "Falta").font(.callout.weight(.semibold)).frame(minWidth: 42).monospacedDigit()
                    Button { poner(k, (v ?? 0) + paso) } label: { Image(systemName: "plus").frame(width: 40, height: 44) }.accessibilityLabel("Más \(x.nombre.lowercased())")
                }
                .foregroundColor(.primary).padding(2).background(Color.pista, in: Capsule())
            }
            .padding(.vertical, 12)
            if !ultima { Raya() }
        }
    }

    private func cafe(_ ultima: Bool) -> some View {
        VStack(spacing: 0) {
            HStack {
                etiqueta(.cafeina)
                HStack(spacing: 0) {
                    Button { ponerTazas((h.cafeina ?? 0) - 1) } label: { Image(systemName: "minus").frame(width: 40, height: 44) }.accessibilityLabel("Menos tazas")
                    Text(h.cafeina.map(String.init) ?? "Falta").font(.callout.weight(.semibold)).frame(minWidth: 42).monospacedDigit()
                    Button { ponerTazas((h.cafeina ?? 0) + 1) } label: { Image(systemName: "plus").frame(width: 40, height: 44) }.accessibilityLabel("Más tazas")
                }
                .foregroundColor(.primary).padding(2).background(Color.pista, in: Capsule())
            }
            .padding(.vertical, 12)
            if (h.cafeina ?? 0) > 0 {
                HStack {
                    Text("Hora de la última taza").font(.callout)
                    Spacer()
                    if let m = h.ultimaTaza {
                        DatePicker("Hora de la última taza", selection: Binding(get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(m % 1440) * 60) }, set: {
                            let c = Calendar.current.dateComponents([.hour, .minute], from: $0), n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
                            // Antes de las 05:00 es la madrugada siguiente.
                            poner(\.ultimaTaza, n < 300 ? n + 1440 : n)
                        }), displayedComponents: .hourAndMinute).labelsHidden()
                    } else {
                        Button("Poner hora") { poner(\.ultimaTaza, 10 * 60) }.font(.callout.weight(.semibold)).foregroundColor(.coach).frame(minHeight: 34)
                    }
                }
                .padding(.leading, 44).padding(.bottom, 12)
            }
            if !ultima { Raya() }
        }
    }

    private func ponerTazas(_ n: Int) {
        var x = h
        x.cafeina = max(0, n)
        if n <= 0 { x.ultimaTaza = nil }
        guardar(x)
    }

    private func tragos(_ ultima: Bool) -> some View {
        // Los días marcados solo con sí conservan su respuesta, sin cantidad.
        let v = h.tragos ?? (h.alcohol == true ? nil : 0)
        return VStack(spacing: 0) {
            HStack {
                etiqueta(.alcohol)
                HStack(spacing: 0) {
                    Button { ponerTragos((v ?? 0) - 1) } label: { Image(systemName: "minus").frame(width: 40, height: 44) }.accessibilityLabel("Menos tragos")
                    Text(v.map(String.init) ?? "Sí").font(.callout.weight(.semibold)).frame(minWidth: 42).monospacedDigit()
                    Button { ponerTragos((v ?? 0) + 1) } label: { Image(systemName: "plus").frame(width: 40, height: 44) }.accessibilityLabel("Más tragos")
                }
                .foregroundColor(.primary).padding(2).background(Color.pista, in: Capsule())
            }
            .padding(.top, 12)
            // La ayuda aparece solo cuando hay algo que contar.
            if v != 0 { Equivalencias().padding(.top, 10).padding(.bottom, 14) } else { Color.clear.frame(height: 12) }
            if !ultima { Raya() }
        }
    }

    private func ponerTragos(_ n: Int) {
        var x = h
        x.anotar(tragos: max(0, n))
        guardar(x)
    }

    @ViewBuilder private var impacto: some View {
        if let r = e.resultado {
            let x = Diario.impacto(r, e.registro)
            if x.listos.isEmpty {
                Vacio(icono: "chart.bar.xaxis", t: "Todavía faltan días", d: "Anota tu diario y duerme con el reloj. Con \(Diario.minimo) días con el hábito y \(Diario.minimo) sin él, verás cuánto cambia tu recuperación.", c: .rec)
            } else {
                Text("Cuánto cambia tu recuperación al día siguiente, últimos 90 días.").font(.callout).padding(.horizontal, 4)
                balanzas("Lo que anotas", x.listos.filter { !$0.solo }, x.listos)
                balanzas("Lo que Zenit ve solo", x.listos.filter(\.solo), x.listos)
                Text("Muestra una relación, no una causa. Una noche con alcohol suele juntar también menos horas de sueño y acostarse tarde.").nota().padding(.horizontal, 4)
            }
            if let t = Diario.tragos(r, e.registro) { SegunTragos(t: t) }
            if !x.faltan.isEmpty {
                Titulo("Faltan días")
                VStack(spacing: 0) {
                    ForEach(x.faltan) { f in Fila(n: f.nombre, v: "\(f.con) y \(f.sin)", d: "Días con y sin el hábito", ultima: f.id == x.faltan.last?.id) }
                }
                .lista()
            }
        }
    }

    @ViewBuilder private func balanzas(_ t: String, _ q: [Impacto], _ todas: [Impacto]) -> some View {
        if !q.isEmpty {
            Titulo(t)
            VStack(spacing: 0) {
                let tope = max(8, todas.map { abs($0.diferencia) }.max() ?? 8)
                ForEach(q) { i in
                    Balanza(n: i.nombre, d: "\(i.con) días" + (i.claro ? "" : ", sin efecto claro"), v: F.signo(i.diferencia), u: "pts", f: i.diferencia / tope,
                            c: !i.claro ? .sub : i.diferencia > 0 ? .rec : .mal, ultima: i.id == q.last?.id)
                }
            }
            .lista()
        }
    }

    @ViewBuilder private var metas: some View {
        if let r = e.resultado {
            let lunes = Cal.lunes(e.hoy), quedan = 6 - (0..<7).first { Cal.sumar(lunes, $0) == e.hoy }!
            Text("Semana del \(F.corto(lunes)) al \(F.corto(Cal.sumar(lunes, 6))). \(quedan == 0 ? "Hoy termina." : quedan == 1 ? "Queda 1 día." : "Quedan \(quedan) días.")").font(.callout).padding(.horizontal, 4)
            VStack(spacing: 0) {
                let q = Diario.semana(r, e.registro, e.hoy)
                ForEach(q) { a in meta(a); if a.id != q.last?.id { Raya() } }
            }
            .lista()
            Text("Toca una meta para cambiar cuántos días quieres cumplirla.").nota().padding(.horizontal, 4)
        }
    }

    private func meta(_ a: Avance) -> some View {
        let c: Color = ["dormir": .sue, "pantalla": .ten, "entrenar": .esf][a.id] ?? .rec
        let abierta = editando == a.id
        return VStack(alignment: .leading, spacing: 9) {
            Button { withAnimation { editando = abierta ? nil : a.id } } label: {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(a.nombre).font(.callout.weight(.semibold))
                        Spacer(minLength: 8)
                        Text("\(a.hecho) de \(a.meta)").font(.system(.body, design: .rounded).weight(.semibold))
                        Text(a.unidad).font(.subheadline).foregroundColor(.sub)
                    }
                    HStack(spacing: 5) { ForEach(0..<a.meta, id: \.self) { j in Capsule().fill(j < a.hecho ? c : .pista).frame(height: 9) } }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if abierta {
                Stepper("Meta: \(a.meta) \(a.unidad) por semana", value: Binding(get: { a.meta }, set: { cambiar(a.id, $0) }), in: 1...7).font(.subheadline)
            }
        }
        .padding(.vertical, 14)
    }

    private func cambiar(_ id: String, _ n: Int) {
        switch id {
        case "dormir": e.registro.metas.dormir = n
        case "pantalla": e.registro.metas.pantalla = n
        case "entrenar": e.registro.metas.entrenar = n
        default: e.registro.metas.creatina = n
        }
    }
}

/// A cuánto equivale un trago, para no tener que pensar en el tipo de alcohol.
private struct Equivalencias: View {
    private let q = [("Cerveza", "330 ml"), ("Vino", "1 copa"), ("Shot", "45 ml"), ("Piscola", "45 ml de pisco")]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("1 trago es una de estas:").font(.footnote.weight(.semibold))
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 6) {
                ForEach(q, id: \.0) { x in (Text(x.0) + Text("  " + x.1).foregroundColor(.sub)).font(.footnote).lineLimit(1).minimumScaleFactor(0.8) }
            }
            Text("Lata de 500 ml o piscola cargada: 1 y medio. Si fueron dos, anota 3.").nota()
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.pista.opacity(0.45), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Recuperación del día siguiente según cuántos tragos.
private struct SegunTragos: View {
    let t: ImpactoTragos

    var body: some View {
        TituloInfo("Alcohol, según cuánto", .alcohol)
        VStack(alignment: .leading, spacing: 0) {
            Text(t.titular).font(.headline).fixedSize(horizontal: false, vertical: true).padding(.vertical, 12)
            ForEach(t.grupos) { g in
                Raya()
                if let d = g.diferencia {
                    BarraTragos(g: g, d: d, tope: t.tope)
                } else {
                    Fila(n: g.nombre, v: "\(min(g.noches, Diario.minimo)) de \(Diario.minimo)", d: "Noches anotadas", ultima: true)
                }
            }
            Text("Contra \(t.sin) noches sin alcohol.").nota().padding(.bottom, 12)
        }
        .lista()
        if let g = t.listos.last, g.pulso != nil || g.hrv != nil || g.sueno != nil {
            VStack(alignment: .leading, spacing: 0) {
                Text("En tu cuerpo, con \(g.nombre)").font(.subheadline.weight(.semibold)).foregroundColor(.sub).padding(.top, 14)
                if let v = g.pulso { Fila(n: "Pulso en reposo", v: F.signo(v), u: "lpm", ultima: g.hrv == nil && g.sueno == nil) }
                if let v = g.hrv { Fila(n: "HRV", v: F.signo(v), u: "ms", ultima: g.sueno == nil) }
                if let v = g.sueno { Fila(n: "Sueño", v: F.signo(v), u: "min", ultima: true) }
            }
            .lista()
        }
    }
}

/// Cuánto cambia la recuperación con esa cantidad. Más roja mientras más baja.
private struct BarraTragos: View {
    let g: GrupoTragos, d: Double, tope: Double
    private var color: Color { d >= 0 ? .rec : d > -10 ? .orange : .mal }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(g.nombre).font(.callout.weight(.semibold))
                Text("\(g.noches) noches").nota()
            }
            .frame(width: 104, alignment: .leading)
            GeometryReader { q in
                ZStack(alignment: .trailing) {
                    Capsule().fill(Color.pista)
                    Capsule().fill(color).frame(width: max(14, q.size.width * min(1, abs(d) / tope)))
                }
            }
            .frame(height: 14).accessibilityHidden(true)
            Numero(F.signo(d), "", 20, color).frame(width: 46, alignment: .trailing)
        }
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }
}

extension Habito {
    var insignia: some View {
        let (i, c): (String, Color) = {
            switch self {
            case .alcohol: return ("wineglass.fill", .edad)
            case .salida: return ("moon.stars.fill", .sue)
            case .cafeina: return ("cup.and.saucer.fill", .esf)
            case .pantalla: return ("iphone", .ten)
            case .creatina: return ("pills.fill", .rec)
            case .suplementos: return ("star.fill", .coach)
            }
        }()
        return Image(systemName: i).font(.system(size: 15)).foregroundColor(.sobre).frame(width: 34, height: 34).background(c, in: Circle())
    }
}

/// Qué hábitos se siguen y a qué hora se recuerda cada uno.
struct HabitosView: View {
    @EnvironmentObject var e: Estado
    @State private var bloqueado = false

    var body: some View {
        Form {
            ForEach(Habito.allCases) { x in
                let si = e.registro.seguidos.contains(x), hora = e.registro.recordatorios?[x.rawValue]
                Section {
                    Toggle(isOn: Binding(get: { si }, set: { seguir(x, $0) })) {
                        HStack(spacing: 10) {
                            x.insignia
                            VStack(alignment: .leading) { Text(x.nombre).font(.callout.weight(.semibold)); Text(x.detalle).nota() }
                        }
                    }
                    if si {
                        Toggle("Recordarme", isOn: Binding(get: { hora != nil }, set: { avisar(x, $0 ? x.horaInicial : nil) }))
                        if let m = hora {
                            DatePicker("Hora", selection: Binding(get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(m) * 60) }, set: {
                                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                                avisar(x, (c.hour ?? 0) * 60 + (c.minute ?? 0))
                            }), displayedComponents: .hourAndMinute)
                        }
                    }
                }
            }
            Section {
                if bloqueado { Button("Permitir avisos en Ajustes del iPhone") { URL(string: UIApplication.openNotificationSettingsURLString).map { UIApplication.shared.open($0) } } }
            } footer: { Text("Si ya anotaste el hábito ese día, no te avisa. Creatina y suplementos siguen avisando hasta que marques que sí. Apagar un hábito no borra lo que ya anotaste.") }
        }
        .navigationTitle("Hábitos y recordatorios").navigationBarTitleDisplayMode(.inline)
    }

    private func seguir(_ x: Habito, _ si: Bool) {
        var q = e.registro.apagados ?? []
        q.removeAll { $0 == x }
        if !si { q.append(x) }
        e.registro.apagados = q
        reprogramar()
    }

    private func avisar(_ x: Habito, _ m: Int?) {
        var q = e.registro.recordatorios ?? [:]
        let nuevo = q[x.rawValue] == nil && m != nil
        q[x.rawValue] = m
        e.registro.recordatorios = q
        guard nuevo, !e.demo else { return reprogramar() }
        Task {
            if !(await Avisos.pedir()) { bloqueado = true; e.registro.recordatorios?[x.rawValue] = nil }
            await Avisos.programar(e.resultado, e.registro)
        }
    }

    private func reprogramar() {
        guard !e.demo else { return }
        Task { await Avisos.programar(e.resultado, e.registro) }
    }
}
