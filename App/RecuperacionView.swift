import SwiftUI

struct RecuperacionView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("vistaRecuperacion") private var vista = Parte.recuperacion.inicial
    @State private var periodo = SelectorPeriodo.inicial

    var body: some View {
        Pantalla(t: "Recuperación") {
            SelectorPeriodo(periodo: $periodo)
            if periodo == .dia { hoy } else { PeriodoRecuperacion(p: periodo).id(periodo) }
        }
    }

    @ViewBuilder private var hoy: some View {
        Text(e.dia?.horaHRV.map { "Hoy, con tu lectura de las \(F.hora($0))" } ?? (e.dia?.hrvNoche == true ? "Hoy, con tus lecturas de la noche" : "Hoy")).font(.subheadline).foregroundColor(.sub)
        if let r = e.resultado, let d = e.dia {
            if let v = d.recuperacion {
                VStack(alignment: .leading, spacing: 12) {
                    if vista == .circulo {
                        VStack(spacing: 14) {
                            Aro(v / 100, lado: 232, marca: r.promedio.map { $0 / 100 }, color: { _ in .recuperacion(v) }) {
                                Centro(F.n(v), "%", Textos.nivel(recuperacion: v), t: 64, c: .recuperacion(v))
                            }
                            if let m = r.promedio { Leyenda("Tu promedio de 30 días: \(F.n(m)) %", .coach) }
                            Text(Textos.saludo(v, ayer: r.ayer)).font(.headline).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 4)
                    } else {
                        Portada(v: F.n(v), u: "%", palabra: Textos.nivel(recuperacion: v), c: .recuperacion(v))
                        Regla(pos: v, c: .recuperacion(v), bajo: r.rangoRecuperacion?.bajo, alto: r.rangoRecuperacion?.alto)
                    }
                    Text(Textos.recuperacion(d)).font(.callout)
                    if d.calibrando { Calibrando(dias: d.diasBase) }
                }
                .tarjeta()
            } else {
                Vacio(icono: "heart", t: "Hoy no hay recuperación", d: "Hace falta dormir con el reloj puesto o hacer Respirar 1 minuto al despertar.", c: .rec)
            }
            HStack(spacing: 0) { Titulo("Qué la explica"); Spacer(); Info(.recuperacion, dia: d, influencias: Diario.influencias(r, e.registro, d)).padding(.top, 12) }.frame(height: 48)
            VStack(spacing: 0) {
                fila(Textos.hrv(d), d.hrv, "ms", 0, .rec, d.horaHRV.map { "Medida al despertar, \(F.hora($0))." } ?? Textos.respiro(d) ?? "", r) { $0.hrvMatinal == d.hrvMatinal && ($0.hrvMatinal || $0.hrvNoche == true) ? $0.hrv?.valor : nil }
                fila(d.pulsoFaltan == nil ? "Pulso en reposo, pesa \(d.hrvMatinal ? 25 : 30)\u{00A0}%" : "Pulso en reposo, todavía no cuenta", d.reposo, "lpm", 0, .rec, "", r) { ($0.noche == nil) == (d.noche == nil) ? $0.reposo?.valor : nil }
                sueno(d, r)
                if d.respiracion != nil { fila("Respiración, solo informativa", d.respiracion, "por min", 1, .ten, "", r, ultima: d.medida == nil) { $0.respiracion?.valor } }
                if d.medida != nil { fila("Medición de 2 minutos, solo informativa", d.medida, "lpm", 0, .rec, d.horaMedida.map { "Con tu reloj, a las \(F.hora($0))." } ?? "", r, ultima: true) { $0.medida?.valor } }
            }
            .lista()
            Text("La HRV se calcula latido a latido (RMSSD), por eso puede no coincidir con el número de Salud, que usa otra fórmula (SDNN).").nota().padding(.horizontal, 4)
            Titulo("Últimos 14 días")
            VStack(alignment: .leading, spacing: 8) {
                Grafico14(r: r).frame(height: 180)
                if r.rangoRecuperacion != nil { Text("La franja es tu rango habitual, con tus últimos 30 días con datos.").nota() }
            }
            .tarjeta()
        }
    }

    private func fila(_ n: String, _ m: Metrica?, _ u: String, _ dec: Int, _ c: Color, _ extra: String, _ r: Resultado, ultima: Bool = false, _ f: @escaping (ResumenDia) -> Double?) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(n).font(.subheadline).foregroundColor(.sub)
                        Numero(m.map { F.n($0.valor, dec) } ?? "--", u)
                    }
                    Spacer()
                    Linea(v: Array(r.dias.suffix(14).compactMap(f).suffix(7)), c: c).frame(width: 92, height: 36)
                }
                if let z = m?.z { Regla(pos: 50 + z * 20, c: c, bajo: 30, alto: 70, h: 20) }
                let t = [m?.rango.map { "Habitual: \(F.n($0.bajo, dec)) a \(F.n($0.alto, dec)) \(u)." } ?? (m == nil ? "Hoy no hay lectura." : "Todavía no hay suficientes días para comparar."), extra].filter { !$0.isEmpty }
                Text(t.joined(separator: " ")).nota()
            }
            .padding(.vertical, 14)
            if !ultima { Raya() }
        }
    }

    private func sueno(_ d: ResumenDia, _ r: Resultado) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sueño, pesa \(d.hrvMatinal ? 25 : 30)\u{00A0}%").font(.subheadline).foregroundColor(.sub)
                        Numero(d.noche.map { F.n($0.puntaje) } ?? "--", "de 100")
                    }
                    Spacer()
                    Linea(v: Array(r.dias.suffix(14).compactMap { $0.noche?.puntaje }.suffix(7)), c: .sue).frame(width: 92, height: 36)
                }
                if let n = d.noche {
                    Barra(f: n.puntaje / 100, c: .sue)
                    Text("Dormiste \(F.duracion(n.minutos)) y necesitabas \(F.duracion(n.necesidad)).").nota()
                }
            }
            .padding(.vertical, 14)
            if d.respiracion != nil || d.medida != nil { Raya() }
        }
    }
}

struct Grafico14: View {
    var r: Resultado
    var body: some View {
        let d = Array(r.dias.suffix(14))
        Canvas { g, s in
            let base = s.height - 26, w = (s.width - 28) / CGFloat(max(1, d.count))
            func y(_ v: Double) -> CGFloat { base - CGFloat(v / 100) * (base - 6) }
            if let q = r.rangoRecuperacion {
                g.fill(Path(roundedRect: CGRect(x: 0, y: y(q.alto), width: s.width - 26, height: y(q.bajo) - y(q.alto)), cornerRadius: 10), with: .color(.rec.opacity(0.13)))
                g.draw(Text(F.n(q.alto)).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width - 10, y: y(q.alto)))
                g.draw(Text(F.n(q.bajo)).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width - 10, y: y(q.bajo)))
            }
            for (i, x) in d.enumerated() {
                let cx = (CGFloat(i) + 0.5) * w
                if let v = x.recuperacion {
                    g.fill(Path(roundedRect: CGRect(x: cx - 6, y: y(v), width: 12, height: max(12, base - y(v))), cornerRadius: 6), with: .color(.recuperacion(v).opacity(i == d.count - 1 ? 1 : 0.7)))
                } else {
                    g.fill(Path(ellipseIn: CGRect(x: cx - 2, y: base - 5, width: 4, height: 4)), with: .color(.pista))
                }
                if i == d.count - 1 || (i % 6 == 0 && i < d.count - 3) {
                    g.draw(Text(i == d.count - 1 ? "Hoy" : F.corto(x.dia)).font(.caption).foregroundColor(.sub), at: CGPoint(x: max(18, cx), y: s.height - 8))
                }
            }
        }
        .accessibilityLabel("Recuperación de 14 días")
        .accessibilityValue(d.compactMap { x in x.recuperacion.map { "\(F.corto(x.dia)): \(F.n($0))" } }.joined(separator: ", "))
    }
}
