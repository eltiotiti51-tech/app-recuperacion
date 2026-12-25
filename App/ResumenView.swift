import SwiftUI

struct ResumenView: View {
    @EnvironmentObject var e: Estado
    var irA: (Int) -> Void
    @AppStorage("vistaRecuperacion") private var verRecuperacion = Parte.recuperacion.inicial
    @AppStorage("vistaSueno") private var verSueno = Parte.sueno.inicial
    @AppStorage("vistaEsfuerzo") private var verEsfuerzo = Parte.esfuerzo.inicial
    @AppStorage("vistaEstres") private var verEstres = Parte.estres.inicial

    var body: some View {
        Pantalla(t: "Resumen", sub: F.largo(e.hoy)) {
            if let r = e.resultado, let d = e.dia {
                if let x = e.registro.receso(e.hoy) {
                    NavigationLink(value: Ruta.receso) {
                        HStack(spacing: 8) {
                            Image(systemName: "pause.circle.fill").foregroundColor(.coach)
                            Text(Textos.receso(x, e.hoy)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.sub)
                        }
                        .tarjeta(14)
                    }
                    .buttonStyle(.plain)
                }
                recuperacion(r, d)
                HStack(alignment: .top, spacing: 12) { sueno(d); esfuerzo(d) }.fixedSize(horizontal: false, vertical: true)
                estres(d)
                Titulo("Para hoy")
                paraHoy(r, d)
                Text("Los puntajes son estimaciones y no reemplazan una evaluación médica.").nota().padding(.horizontal, 4)
            } else if e.cargando {
                VStack(spacing: 14) {
                    ProgressView()
                    Text("Leyendo tus datos de Salud. La primera vez puede tardar un minuto.").font(.subheadline).foregroundColor(.sub).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 60)
            } else {
                Vacio(icono: "heart.text.square", t: "Todavía no hay datos", d: "Desliza hacia abajo para volver a leer Salud.", c: .rec)
            }
        }
        .refreshable { await e.actualizar(forzar: true) }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(value: Ruta.ajustes) { Image(systemName: "gearshape") }.accessibilityLabel("Ajustes")
            }
        }
    }

    private func recuperacion(_ r: Resultado, _ d: ResumenDia) -> some View {
        NavigationLink(value: Ruta.recuperacion) {
            VStack(alignment: .leading, spacing: 12) {
                Cabecera(icono: "heart.fill", t: "Recuperación", c: .rec, extra: d.horaHRV.map(F.hora) ?? "")
                if verRecuperacion == .circulo, let v = d.recuperacion { circulo(v, r, d) } else {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        if let v = d.recuperacion {
                            Numero(F.n(v), "%", 62)
                            Text(Textos.nivel(recuperacion: v)).font(.headline).foregroundColor(.recuperacion(v))
                        } else {
                            Numero("--", "%", 62, .sub)
                            Text("Falta la noche").font(.headline).foregroundColor(.sub)
                        }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 8)
                    Semana(dias: Array(r.dias.suffix(7)), alto: 80) { x in x.recuperacion.map { ($0 / 100, .recuperacion($0)) } }
                        .frame(width: 154)
                }
                }
                if let v = d.recuperacion {
                    if verRecuperacion == .linea { Regla(pos: v, c: .recuperacion(v), bajo: r.rangoRecuperacion?.bajo, alto: r.rangoRecuperacion?.alto) }
                    HStack {
                        if verRecuperacion == .circulo { if let m = r.promedio { Leyenda("Promedio: \(F.n(m)) %", .coach) } }
                        else if let g = r.rangoRecuperacion { Text("Habitual: \(F.n(g.bajo)) a \(F.n(g.alto))") }
                        Spacer()
                        if let m = d.meta { Text("Meta de esfuerzo: \(F.n(m.bajo)) a \(F.n(m.alto))") }
                    }
                    .nota()
                    Text(Textos.recuperacion(d)).font(.callout).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                    if d.calibrando { Calibrando(dias: d.diasBase) }
                } else {
                    Text("Duerme con el reloj puesto y, al despertar, abre Respirar en el Watch durante 1 minuto.").font(.callout).foregroundColor(.sub)
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                }
            }
            .tarjeta()
        }
        .buttonStyle(.plain).contextMenu { MenuVista(p: .recuperacion, v: $verRecuperacion) }
    }

    private func circulo(_ v: Double, _ r: Resultado, _ d: ResumenDia) -> some View {
        HStack(spacing: 16) {
            Aro(v / 100, lado: 142, marca: r.promedio.map { $0 / 100 }, color: { _ in .recuperacion(v) }) {
                Centro(F.n(v), "%", Textos.nivel(recuperacion: v), t: 38, c: .recuperacion(v))
            }
            Semana(dias: Array(r.dias.suffix(7)), alto: 84) { x in x.recuperacion.map { ($0 / 100, .recuperacion($0)) } }
        }
    }

    private func sueno(_ d: ResumenDia) -> some View {
        NavigationLink(value: Ruta.sueno) {
            VStack(alignment: .leading, spacing: 12) {
                Cabecera(icono: "moon.fill", t: "Sueño", c: .sue)
                if verSueno == .circulo, let n = d.noche {
                    Aro(n.puntaje / 100, lado: 112, color: { _ in .sue }) { Centro(F.n(n.puntaje), "", "de 100", t: 32) }.frame(maxWidth: .infinity)
                    Tiempo(m: n.minutos, t: 22)
                    Text("\(F.n(n.suficiencia * 100)) % de lo necesario\nDeuda: \(F.duracion(d.deuda ?? 0))").nota()
                } else if let n = d.noche {
                    Tira(n: n).frame(height: 28)
                    Tiempo(m: n.minutos, t: 28)
                    Text("\(F.n(n.suficiencia * 100)) % de lo necesario\nDeuda: \(F.duracion(d.deuda ?? 0))").nota()
                } else {
                    Numero("--", "", 32, .sub)
                    Text("No hay sueño registrado anoche").nota()
                }
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity).tarjeta()
        }
        .buttonStyle(.plain).contextMenu { MenuVista(p: .sueno, v: $verSueno) }
    }

    private func esfuerzo(_ d: ResumenDia) -> some View {
        NavigationLink(value: Ruta.esfuerzo) {
            VStack(alignment: .leading, spacing: 12) {
                Cabecera(icono: "bolt.fill", t: "Esfuerzo", c: .esf)
                if verEsfuerzo == .circulo {
                    Aro(d.esfuerzo.map { $0 / 21 }, lado: 112, banda: d.meta.map { $0.bajo / 21...max($0.bajo, $0.alto) / 21 }, color: { _ in .esf }) { Centro(d.esfuerzo.map { F.n($0, 1) } ?? "--", "", "de 21", t: 32) }.frame(maxWidth: .infinity)
                    if let v = d.esfuerzo { Numero(Textos.nivel(esfuerzo: v), "", 22) }
                } else {
                Regla(pos: (d.esfuerzo ?? 0) / 21 * 100, c: .esf, bajo: d.meta.map { $0.bajo / 21 * 100 }, alto: d.meta.map { $0.alto / 21 * 100 }, marcas: 25, h: 28)
                Numero(d.esfuerzo.map { F.n($0, 1) } ?? "--", "de 21", 28)
                }
                Text(meta(d)).nota()
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity).tarjeta()
        }
        .buttonStyle(.plain).contextMenu { MenuVista(p: .esfuerzo, v: $verEsfuerzo) }
    }

    private func meta(_ d: ResumenDia) -> String {
        guard let e = d.esfuerzo else { return "Aún sin pulso suficiente" }
        guard let m = d.meta else { return d.receso != nil ? "En receso, sin meta" : "\(F.miles(d.pasos)) pasos" }
        return (e < m.bajo ? "Bajo tu meta de hoy, " : e > m.alto ? "Sobre tu meta de hoy, " : "Dentro de tu meta de hoy, ") + "\(F.n(m.bajo)) a \(F.n(m.alto))"
    }

    private func estres(_ d: ResumenDia) -> some View {
        NavigationLink(value: Ruta.estres) {
            VStack(alignment: .leading, spacing: 10) {
                Cabecera(icono: "waveform.path", t: "Estrés", c: .ten, extra: d.ultimoEstres.map { F.hora($0.t) } ?? "")
                HStack(alignment: .bottom, spacing: 12) {
                    if verEstres == .circulo { Velocimetro(v: d.ultimoEstres?.valor, lado: 122) }
                    else if let u = d.ultimoEstres?.valor { Numero(F.n(u, 1), Textos.nivel(estres: u).lowercased(), 32) } else { Numero("--", "", 32, .sub) }
                    Spacer()
                    EstresMini(p: d.estres).frame(width: verEstres == .circulo ? 178 : 196, height: verEstres == .circulo ? 78 : 66)
                }
                if let t = Textos.provisorio(d) { Text(t).nota().multilineTextAlignment(.leading) }
                if !d.estresBase { Text("Calibrando: necesita unos días con el reloj puesto.").nota() }
            }
            .tarjeta()
        }
        .buttonStyle(.plain).contextMenu { MenuVista(p: .estres, v: $verEstres) }
    }

    private func paraHoy(_ r: Resultado, _ d: ResumenDia) -> some View {
        VStack(spacing: 0) {
            let h = e.registro.habitos[e.hoy] ?? Habitos()
            Button { irA(1) } label: { Enlace(icono: "book.closed.fill", c: .rec, t: h.anotados == 6 ? "Diario completo" : "Completa tu diario", d: h.anotados == 6 ? "Anotaste los 6 hábitos de hoy" : "Llevas \(h.anotados) de 6 hábitos") }
            Raya()
            NavigationLink(value: Ruta.estres) { Enlace(icono: "wind", c: .ten, t: "Respirar al despertar", d: (d.horaHRV ?? d.horaRespiro).map { "Listo a las \(F.hora($0))" } ?? "1 minuto acostado, antes del café") }
            Raya()
            Button { irA(2) } label: { Enlace(icono: "bubble.left.fill", c: .coach, t: "Pregúntale al coach", d: "¿A qué hora me conviene dormir hoy?") }
            Raya()
            NavigationLink(value: Ruta.edad) { Enlace(icono: "person.fill", c: .edad, t: "Edad corporal", d: "Con tus últimos 6 meses", v: r.edad.map { F.n($0.estimada, 1) }) }
        }
        .buttonStyle(.plain).lista()
    }
}

struct Enlace: View {
    var icono: String, c: Color, t: String, d: String
    var v: String? = nil
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icono).font(.system(size: 15, weight: .semibold)).foregroundColor(.sobre)
                .frame(width: 32, height: 32).background(c, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(t).font(.callout.weight(.semibold))
                Text(d).nota()
            }
            Spacer(minLength: 4)
            if let v { Numero(v, "", 21, c) }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.sub)
        }
        .padding(.vertical, 12).contentShape(Rectangle())
    }
}

/// Siete columnas con la letra del día.
struct Semana: View {
    var dias: [ResumenDia], alto: CGFloat, v: (ResumenDia) -> (Double, Color)?
    var body: some View {
        HStack(alignment: .bottom, spacing: 9) {
            ForEach(dias) { d in
                let u = d.dia == dias.last?.dia
                VStack(spacing: 5) {
                    if let (f, c) = v(d) { Capsule().fill(c).opacity(u ? 1 : 0.42).frame(width: 12, height: max(12, alto * f)) }
                    else { Capsule().fill(Color.pista).frame(width: 12, height: 12) }
                    Text(F.letra(d.dia)).font(.caption.weight(.semibold)).foregroundColor(u ? .primary : .sub)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: alto + 22, alignment: .bottom).accessibilityHidden(true)
    }
}

/// La noche de un vistazo: tramos dormido y ratos despierto.
struct Tira: View {
    var n: Noche
    var body: some View {
        Canvas { g, s in
            let total = max(1, n.b - n.a)
            var cortes: [(Double, Double, Bool)] = [], t = n.a
            for h in n.despierto { cortes.append((t, h.a, false)); cortes.append((h.a, h.b, true)); t = h.b }
            cortes.append((t, n.b, false))
            for (a, b, d) in cortes where b > a {
                let x = CGFloat((a - n.a) / total) * s.width, w = CGFloat((b - a) / total) * s.width
                g.fill(Path(roundedRect: CGRect(x: x + 1, y: 0, width: max(2, w - 2), height: s.height), cornerRadius: min(8, w / 2.2)), with: .color(d ? .mal : .sue))
            }
        }
        .accessibilityHidden(true)
    }
}

struct EstresMini: View {
    var p: [PuntoEstres]
    var body: some View {
        // Una columna por hora, con el mínimo y el máximo.
        let horas = Dictionary(grouping: p) { Cal.c.component(.hour, from: Date(timeIntervalSince1970: $0.t)) }
        let desde = min(14, p.prefix(64).last { $0.tipo == .durmiendo }.map { Cal.c.component(.hour, from: Date(timeIntervalSince1970: $0.t)) }
            ?? horas.filter { $0.value.contains { $0.tipo != .sinReloj } }.keys.min() ?? 9)
        Canvas { g, s in
            let n = 24 - desde, w = s.width / CGFloat(n), base = s.height - 16
            for h in desde..<24 {
                let x = CGFloat(h - desde) * w, q = horas[h] ?? [], v = q.compactMap(\.valor)
                func y(_ e: Double) -> CGFloat { base - CGFloat(e / 3) * base }
                if let a = v.min(), let b = v.max() {
                    let alto = max(9, y(a) - y(b))
                    g.fill(Path(roundedRect: CGRect(x: x + w * 0.2, y: max(0, min(base - alto, (y(a) + y(b)) / 2 - alto / 2)), width: w * 0.6, height: alto), cornerRadius: w * 0.3), with: .color(.ten))
                } else if q.contains(where: { $0.tipo == .movimiento }) {
                    g.fill(Path(roundedRect: CGRect(x: x + w * 0.2, y: base * 0.35, width: w * 0.6, height: base * 0.45), cornerRadius: w * 0.3), with: .color(.esf.opacity(0.42)))
                } else {
                    g.fill(Path(ellipseIn: CGRect(x: x + w / 2 - 1.2, y: base - 4, width: 2.4, height: 2.4)), with: .color(.pista))
                }
                if (h - desde) % 4 == 0 { g.draw(Text("\(h)").font(.caption2).foregroundColor(.sub), at: CGPoint(x: x + w / 2, y: s.height - 6)) }
            }
        }
        .accessibilityHidden(true)
    }
}
