import SwiftUI

struct RecuperacionView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("estiloRecuperacion") private var estilo = EstiloRecuperacion.circulo
    var body: some View {
        Pantalla(t: "Recuperación", sub: e.dia?.horaHRV.map { "Hoy, con tu lectura de las \(F.hora($0))" } ?? "Hoy") {
            if let r = e.resultado, let d = e.dia {
                if let v = d.recuperacion {
                    VStack(alignment: .leading, spacing: 12) {
                        if estilo == .circulo {
                            VStack(spacing: 14) {
                                Circulo(v: v, promedio: r.promedio, c: .recuperacion(v), lado: 216)
                                Text(Textos.saludo(v, ayer: r.ayer)).font(.headline).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                                HStack(alignment: .top) {
                                    Dato(n: "Ayer", v: r.ayer.map { F.n($0) } ?? "--", u: "%")
                                    Dato(n: "Promedio", v: r.promedio.map { F.n($0) } ?? "--", u: "%")
                                    Dato(n: "Meta de esfuerzo", v: d.meta.map { "\(F.n($0.bajo)) a \(F.n($0.alto))" } ?? "--", u: "")
                                }
                                Raya()
                            }
                            .frame(maxWidth: .infinity).padding(.top, 6)
                        } else {
                            Portada(v: F.n(v), u: "%", palabra: Textos.nivel(recuperacion: v), c: .recuperacion(v))
                            Regla(pos: v, c: .recuperacion(v), bajo: r.rangoRecuperacion?.bajo, alto: r.rangoRecuperacion?.alto)
                        }
                        Text(Textos.recuperacion(d)).font(.callout)
                        if estilo == .circulo, r.promedio != nil { Text("La marca en el círculo es tu promedio de los últimos 30 días.").nota() }
                        if d.calibrando { Calibrando(dias: d.diasBase) }
                    }
                    .tarjeta()
                } else {
                    Vacio(icono: "heart", t: "Hoy no hay recuperación", d: "Hace falta dormir con el reloj puesto o hacer Respirar 1 minuto al despertar.", c: .rec)
                }
                Titulo("Qué la explica")
                VStack(spacing: 0) {
                    fila(d.hrvMatinal ? "HRV matinal, pesa 50 %" : "HRV de los últimos días, pesa 40 %", d.hrv, "ms", 0, .rec, d.horaHRV.map { "Medida al despertar, \(F.hora($0))." } ?? "", r) { $0.hrv?.valor }
                    fila("Pulso en reposo, pesa \(d.hrvMatinal ? 25 : 30) %", d.reposo, "lpm", 0, .rec, "", r) { $0.reposo?.valor }
                    sueno(d, r)
                    if d.respiracion != nil { fila("Respiración, solo informativa", d.respiracion, "por min", 1, .ten, "", r, ultima: true) { $0.respiracion?.valor } }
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
                        Text("Sueño, pesa \(d.hrvMatinal ? 25 : 30) %").font(.subheadline).foregroundColor(.sub)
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
            if d.respiracion != nil { Raya() }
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
