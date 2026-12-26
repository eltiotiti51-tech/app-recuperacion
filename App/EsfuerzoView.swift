import SwiftUI

struct EsfuerzoView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("vistaEsfuerzo") private var vista = Parte.esfuerzo.inicial
    private let zonas: [(String, Color)] = [("Muy ligero", Color(claro: 0x0B7285, oscuro: 0x40C8E0)), ("Ligero", Color(claro: 0x1A7F37, oscuro: 0x30D158)),
                                            ("Moderado", Color(claro: 0xC79200, oscuro: 0xFFD60A)), ("Duro", Color(claro: 0xD96A00, oscuro: 0xFF9F0A)), ("Máximo", Color(claro: 0xD12C24, oscuro: 0xFF453A))]

    var body: some View {
        Pantalla(t: "Esfuerzo", sub: e.resultado.map { "Hoy hasta las \(F.hora($0.calculado))" } ?? "Hoy") {
            if let r = e.resultado, let d = e.dia {
                VStack(alignment: .leading, spacing: 12) {
                    if vista == .circulo {
                        VStack(spacing: 14) {
                            Aro(d.esfuerzo.map { $0 / 21 }, lado: 220, banda: d.meta.map { $0.bajo / 21...max($0.bajo, $0.alto) / 21 }, color: { _ in .esf }) {
                                Centro(d.esfuerzo.map { F.n($0, 1) } ?? "--", "", d.esfuerzo.map { Textos.nivel(esfuerzo: $0) } ?? "", t: 60)
                            }
                            if let m = d.meta { Leyenda("Meta de hoy: \(F.n(m.bajo)) a \(F.n(m.alto)) de 21", .esf.opacity(0.42)) }
                        }
                        .frame(maxWidth: .infinity).padding(.top, 4)
                    } else {
                        Portada(v: d.esfuerzo.map { F.n($0, 1) } ?? "--", u: "de 21", palabra: d.esfuerzo.map { Textos.nivel(esfuerzo: $0) } ?? "", c: .esf)
                        Regla(pos: (d.esfuerzo ?? 0) / 21 * 100, c: .esf, bajo: d.meta.map { $0.bajo / 21 * 100 }, alto: d.meta.map { $0.alto / 21 * 100 })
                    }
                    Text(Textos.esfuerzo(d)).font(.callout)
                }
                .tarjeta()
                Titulo("Zonas de pulso")
                VStack(spacing: 12) {
                    let tope = max(1, d.zonas.max() ?? 1)
                    ForEach((0..<5).reversed(), id: \.self) { i in
                        HStack(spacing: 8) {
                            (Text("\(i + 1) ").font(.system(.subheadline, design: .rounded).bold()) + Text(zonas[i].0).font(.subheadline).foregroundColor(.sub)).frame(width: 108, alignment: .leading)
                            Barra(f: d.zonas[i] / tope, c: zonas[i].1, h: 16)
                            Text(F.duracion(d.zonas[i])).font(.system(.subheadline, design: .rounded).weight(.semibold)).frame(width: 76, alignment: .trailing).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    Text("Calculadas con un pulso máximo de \(F.n(r.pulsoMaximo)) lpm.").nota().frame(maxWidth: .infinity, alignment: .leading)
                }
                .tarjeta()
                if !d.actividades.isEmpty { actividades(d) }
                hevy(d)
                anteriores(r)
                VStack(spacing: 0) {
                    Fila(n: "Tiempo de fuerza", v: F.duracion(d.minutosFuerza))
                    Fila(n: "Pasos", v: F.miles(d.pasos))
                    Fila(n: "Energía activa", v: F.miles(d.energia), u: "kcal")
                    Fila(n: "VO₂ máx.", v: r.vo2.map { F.n($0, 1) } ?? "--", u: "ml/kg/min", d: r.vo2Cambio.map { abs($0) < 0.5 ? "Estable en 3 meses" : "\($0 > 0 ? "Subió" : "Bajó") \(F.n(abs($0), 1)) en 3 meses" } ?? "", ultima: true)
                }
                .lista()
                Titulo("Últimos 7 días")
                semana(Array(r.dias.suffix(7))).tarjeta()
            }
        }
    }

    private func actividades(_ d: ResumenDia) -> some View {
        Group {
            Titulo("Actividades")
            VStack(spacing: 0) {
                ForEach(d.actividades) { a in
                    fila(a, ultima: a.id == d.actividades.last?.id)
                }
            }
            .lista()
        }
    }

    @ViewBuilder private func anteriores(_ r: Resultado) -> some View {
        let q = Array(r.dias.dropLast().flatMap(\.actividades).suffix(5).reversed())
        if !q.isEmpty {
            Titulo("Actividades anteriores")
            VStack(spacing: 0) { ForEach(q) { a in fila(a, fecha: true, ultima: a.id == q.last?.id) } }.lista()
        }
    }

    private func fila(_ a: Actividad, fecha: Bool = false, ultima: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(a.nombre).font(.callout.weight(.semibold))
                        Text((fecha ? F.corto(Cal.dia(a.a)) + ", " : "") + "\(F.hora(a.a)) a \(F.hora(a.b))" + (a.km.map { ", \(F.n($0, 1)) km" } ?? "")).nota()
                        Text((a.pulso.map { "Pulso medio \(F.n($0))" } ?? "Sin pulso suficiente: estimado por duración") + (a.origen.map { ". \($0)" } ?? "")).nota()
                    }
                    Spacer(minLength: 4)
                    Numero((a.estimado ? "≈ " : "") + F.n(a.esfuerzo, 1), "", 21)
                }
                if let z = a.zonas, z.reduce(0, +) >= 1 {
                    let total = z.reduce(0, +)
                    GeometryReader { g in
                        HStack(spacing: 2) {
                            ForEach(0..<5, id: \.self) { i in
                                if z[i] >= 1 { RoundedRectangle(cornerRadius: 3).fill(zonas[i].1).frame(width: max(4, (g.size.width - 8) * CGFloat(z[i] / total))) }
                            }
                        }
                    }
                    .frame(height: 10).accessibilityHidden(true)
                    HStack(spacing: 12) {
                        ForEach(0..<5, id: \.self) { i in
                            if z[i] >= 1 {
                                HStack(spacing: 4) {
                                    Circle().fill(zonas[i].1).frame(width: 8, height: 8)
                                    Text("Z\(i + 1) \(F.n(z[i]))").font(.caption.weight(.semibold)).monospacedDigit()
                                }
                                .accessibilityElement().accessibilityLabel("Zona \(i + 1), \(F.duracion(z[i]))")
                            }
                        }
                        Text("min").font(.caption).foregroundColor(.sub)
                    }
                }
                if let t = Textos.abierto(a) { Text(t).nota() }
            }
            .padding(.vertical, 13)
            if !ultima { Raya() }
        }
    }

    @ViewBuilder private func hevy(_ d: ResumenDia) -> some View {
        if let s = e.sesiones.last(where: { Cal.dia($0.a) <= e.hoy }) {
            let t = s.tonelaje(e.registro), ant = Hevy.anterior(s, e.sesiones)
            VStack(alignment: .leading, spacing: 10) {
                Cabecera(icono: "dumbbell.fill", t: "Tonelaje", c: .esf, extra: Cal.dia(s.a) == e.hoy ? "Hoy, desde Hevy" : F.corto(Cal.dia(s.a)) + ", desde Hevy", flecha: false)
                HStack(alignment: .bottom) {
                    Numero(F.miles(t), "kg", 36)
                    Spacer()
                    Linea(v: e.sesiones.filter { $0.a <= s.a }.suffix(8).map { $0.tonelaje(e.registro) }, c: .esf).frame(width: 120, height: 44)
                }
                let cambio = ant.map { p -> String in
                    let q = p.tonelaje(e.registro)
                    guard q > 0 else { return "" }
                    let x = (t / q - 1) * 100
                    return abs(x) < 1 ? " Igual que tu sesión parecida anterior." : " \(F.n(abs(x))) % \(x > 0 ? "más" : "menos") que tu sesión parecida anterior."
                } ?? ""
                Text("\(s.titulo): \(s.seriesUtiles) series.\(cambio)").nota()
                if s.repsCorporales > 0 { Text("Aparte, \(F.n(s.repsCorporales)) repeticiones con tu peso corporal.").nota() }
                if !e.dudas.isEmpty { NavigationLink(value: Ruta.mancuernas) { Text("Revisar \(e.dudas.count) pesos con mancuernas").font(.subheadline.weight(.semibold)).foregroundColor(.esf).frame(minHeight: 44) } }
            }
            .tarjeta()
        } else {
            Vacio(icono: "dumbbell", t: "Carga tus entrenamientos de Hevy", d: "En Hevy exporta tus entrenamientos y, en la hoja de compartir, elige esta app.", c: .esf)
        }
    }

    private func semana(_ q: [ResumenDia]) -> some View {
        Canvas { g, s in
            let w = s.width / 7, base = s.height - 22
            for (i, d) in q.enumerated() {
                let cx = (CGFloat(i) + 0.5) * w, u = i == q.count - 1
                if let x = d.esfuerzo {
                    let h = max(8, CGFloat(x / 21) * (base - 20))
                    g.fill(Path(roundedRect: CGRect(x: cx - 11, y: base - h, width: 22, height: h), cornerRadius: 8), with: .color(.esf.opacity(u ? 1 : 0.42)))
                    g.draw(Text(F.n(x, 1)).font(.footnote.weight(.semibold)), at: CGPoint(x: cx, y: base - h - 11))
                } else { g.fill(Path(ellipseIn: CGRect(x: cx - 2, y: base - 5, width: 4, height: 4)), with: .color(.pista)) }
                g.draw(Text(F.letra(d.dia)).font(.caption).foregroundColor(.sub), at: CGPoint(x: cx, y: s.height - 7))
            }
        }
        .frame(height: 170)
        .accessibilityLabel("Esfuerzo de los últimos 7 días")
        .accessibilityValue(q.compactMap { d in d.esfuerzo.map { "\(F.corto(d.dia)): \(F.n($0, 1))" } }.joined(separator: ", "))
    }
}
