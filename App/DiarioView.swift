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
                Text(h.anotados == 6 ? "Diario completo." : "Anotaste \(h.anotados) de 6 hábitos.").font(.callout)
                Spacer()
                Button { atras += 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.disabled(atras >= 13).accessibilityLabel("Día anterior")
                Text(atras == 0 ? "Hoy" : atras == 1 ? "Ayer" : F.corto(dia)).font(.subheadline.weight(.semibold)).frame(minWidth: 48)
                Button { atras -= 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }.disabled(atras == 0).accessibilityLabel("Día siguiente")
            }
            .padding(.leading, 4)
            VStack(spacing: 0) {
                siNo("wineglass.fill", .edad, "Alcohol", "Cualquier cantidad", \.alcohol)
                siNo("moon.stars.fill", .sue, "Salida de noche", "Después de las 02:00", \.salida)
                cuenta("cup.and.saucer.fill", .esf, "Cafeína", "Tazas", \.cafeina, 1)
                cuenta("iphone", .ten, "Pantalla", "Minutos en cama", \.pantalla, 15)
                siNo("pills.fill", .rec, "Creatina", "Dosis del día", \.creatina)
                siNo("star.fill", .coach, "Suplementos", "Los de siempre", \.suplementos, ultima: true)
            }
            .lista()
            Text("El impacto aparece cuando hay al menos \(Diario.minimo) días con el hábito y \(Diario.minimo) sin él.").nota().padding(.horizontal, 4)
        }
    }

    private func poner<T>(_ k: WritableKeyPath<Habitos, T?>, _ v: T?) {
        var x = h
        x[keyPath: k] = v
        let antes = h.anotados
        e.registro.habitos[dia] = x
        if !e.demo, (antes == 6) != (x.anotados == 6) { Task { await Avisos.programar(e.resultado, e.registro) } }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func etiqueta(_ i: String, _ c: Color, _ t: String, _ d: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: i).font(.system(size: 15)).foregroundColor(.sobre).frame(width: 34, height: 34).background(c, in: Circle())
            VStack(alignment: .leading) { Text(t).font(.callout.weight(.semibold)); Text(d).nota() }
            Spacer(minLength: 0)
        }
    }

    private func siNo(_ i: String, _ c: Color, _ t: String, _ d: String, _ k: WritableKeyPath<Habitos, Bool?>, ultima: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack {
                etiqueta(i, c, t, d)
                HStack(spacing: 0) {
                    ForEach([false, true], id: \.self) { v in
                        let on = h[keyPath: k] == v
                        Button(v ? "Sí" : "No") { poner(k, on ? nil : v) }
                            .font(.callout.weight(.semibold)).foregroundColor(on && v ? .sobre : .primary).frame(width: 46, height: 44)
                            .background(on ? (v ? Color.coach : .segmento) : .clear, in: Capsule())
                            .accessibilityLabel("\(t): \(v ? "sí" : "no")").accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(2).background(Color.pista, in: Capsule())
            }
            .padding(.vertical, 12)
            if !ultima { Raya() }
        }
    }

    private func cuenta(_ i: String, _ c: Color, _ t: String, _ d: String, _ k: WritableKeyPath<Habitos, Int?>, _ paso: Int) -> some View {
        VStack(spacing: 0) {
            HStack {
                etiqueta(i, c, t, d)
                HStack(spacing: 0) {
                    let v = h[keyPath: k]
                    Button { poner(k, max(0, (v ?? 0) - paso)) } label: { Image(systemName: "minus").frame(width: 40, height: 44) }.accessibilityLabel("Menos \(t.lowercased())")
                    Text(v.map(String.init) ?? "Falta").font(.callout.weight(.semibold)).frame(minWidth: 42).monospacedDigit()
                    Button { poner(k, (v ?? 0) + paso) } label: { Image(systemName: "plus").frame(width: 40, height: 44) }.accessibilityLabel("Más \(t.lowercased())")
                }
                .foregroundColor(.primary).padding(2).background(Color.pista, in: Capsule())
            }
            .padding(.vertical, 12)
            Raya()
        }
    }

    @ViewBuilder private var impacto: some View {
        if let r = e.resultado {
            let x = Diario.impacto(r, e.registro)
            if x.listos.isEmpty {
                Vacio(icono: "chart.bar.xaxis", t: "Todavía faltan días", d: "Anota tu diario y duerme con el reloj. Con \(Diario.minimo) días con el hábito y \(Diario.minimo) sin él, verás cuánto cambia tu recuperación.", c: .rec)
            } else {
                Text("Cuánto cambia tu recuperación al día siguiente, últimos 90 días.").font(.callout).padding(.horizontal, 4)
                VStack(spacing: 0) {
                    let tope = max(8, x.listos.map { abs($0.diferencia) }.max() ?? 8)
                    ForEach(x.listos) { i in
                        Balanza(n: i.nombre, d: "\(i.con) días" + (i.claro ? "" : ", sin efecto claro"), v: F.signo(i.diferencia), u: "pts", f: i.diferencia / tope,
                                c: !i.claro ? .sub : i.diferencia > 0 ? .rec : .mal, ultima: i.id == x.listos.last?.id)
                    }
                }
                .lista()
                Text("Muestra una relación, no una causa. Una salida suele juntar alcohol, menos sueño y más pantalla.").nota().padding(.horizontal, 4)
            }
            if !x.faltan.isEmpty {
                Titulo("Faltan días")
                VStack(spacing: 0) {
                    ForEach(x.faltan) { f in Fila(n: f.nombre, v: "\(f.con) y \(f.sin)", d: "Días con y sin el hábito", ultima: f.id == x.faltan.last?.id) }
                }
                .lista()
            }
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
