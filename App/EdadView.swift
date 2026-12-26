import SwiftUI

struct EdadView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("vistaEdad") private var vista = Parte.edad.inicial
    var body: some View {
        Pantalla(t: "Edad corporal", sub: "Con tus últimos 6 meses") {
            if let x = e.resultado?.edad {
                VStack(alignment: .leading, spacing: 12) {
                    HStack { Text(x.titular).font(.headline); Spacer(); Info(.edad).frame(height: 24) }
                    if vista == .circulo { circulo(x) } else { Numero(x.rango, "años", 60, .edad); escala(x).frame(height: 58) }
                    Text("El punto es lo más probable. Tu edad real, \(F.n(floor(x.real))), \(x.acorde ? "cabe en el rango: no hay una diferencia clara." : "queda fuera del rango.")").font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                .tarjeta()
                Titulo("Qué la mueve")
                VStack(spacing: 0) {
                    let tope = max(1, x.factores.map { abs($0.anos) }.max() ?? 1)
                    ForEach(x.factores) { f in
                        HStack(spacing: 4) {
                            Balanza(n: f.nombre, d: f.detalle, v: F.signo(f.anos, 1), u: "años", f: f.anos / tope, c: abs(f.anos) < 0.05 ? .sub : f.anos < 0 ? .rec : .esf, ultima: true)
                            Info(.factor(f, x)).padding(.trailing, -10)
                        }
                        if f.id != x.factores.last?.id { Raya() }
                    }
                }
                .lista()
                if let q = x.fuera, !q.isEmpty {
                    Titulo("No cuenta por ahora")
                    VStack(spacing: 0) {
                        ForEach(q) { f in
                            HStack(spacing: 4) {
                                VStack(alignment: .leading, spacing: 1) { Text(f.nombre).font(.callout.weight(.semibold)); Text(f.detalle).nota() }
                                Spacer()
                                Info(.factor(f, x)).padding(.trailing, -10)
                            }
                            .padding(.vertical, 6)
                            if f.id != q.last?.id { Raya() }
                        }
                    }
                    .lista()
                    NavigationLink(value: Ruta.datos) { Text("Ver qué datos faltan").font(.callout).foregroundColor(.coach) }.padding(.horizontal, 6)
                }
                TituloInfo("Ritmo", .ritmo)
                VStack(alignment: .leading, spacing: 10) {
                    if let r = x.ritmo {
                        HStack(alignment: .bottom) {
                            Text("Últimos 30 días contra tus 6 meses").nota()
                            Spacer()
                            Numero(F.n(r, 1), "x", 34)
                        }
                        Regla(pos: (r - 0.5) * 100, c: .edad, bajo: 0, alto: 50, h: 24)
                        HStack { Text("Mejor"); Spacer(); Text("1,0x"); Spacer(); Text("Peor") }.nota()
                    } else {
                        Text(x.pausa == true ? "En pausa: hubo receso deportivo en los últimos 30 días." : "Hacen falta más datos de este mes.").font(.callout).foregroundColor(.sub)
                    }
                }
                .tarjeta()
                if e.registro.receso(e.hoy) == nil, let a = Textos.ayuda(x) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Lo que más ayudaría").font(.subheadline.weight(.semibold)).foregroundColor(.edad)
                        Text(a.titulo).font(.title3.bold())
                        Text(a.detalle).font(.subheadline).foregroundColor(.sub)
                    }
                    .tarjeta()
                }
            } else {
                Vacio(icono: "person", t: "Todavía no se puede estimar", d: e.registro.nacimiento == nil ? "Falta tu fecha de nacimiento. Puedes ponerla en Ajustes." : "Hacen falta más datos de los últimos 6 meses.", c: .edad)
            }
            Text("Es una estimación para ver tendencias, no una medida médica.").nota().padding(.horizontal, 4)
        }
    }

    private func circulo(_ x: EdadCorporal) -> some View {
        let lo = floor(min(x.real, x.estimada) - 5), hi = ceil(max(x.real, x.estimada) + 5)
        func p(_ a: Double) -> Double { (a - lo) / (hi - lo) }
        return VStack(spacing: 12) {
            VStack(spacing: 0) {
                Aro(p(x.estimada), lado: 232, banda: p(x.bajo ?? x.estimada)...p(x.alto ?? x.estimada), marca: p(x.real), colorMarca: .primary, giro: 250, color: { _ in .edad }) {
                    Centro(x.rango, "", "años", t: 44)
                }
                HStack { Text(F.n(lo)); Spacer(); Text(F.n(hi)) }.font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundColor(.sub).frame(width: 176).accessibilityHidden(true)
            }
            Leyenda("Tu edad real: \(F.n(floor(x.real)))", .primary)
        }
        .frame(maxWidth: .infinity).padding(.top, 4)
    }

    private func escala(_ x: EdadCorporal) -> some View {
        let lo = floor(min(x.real, x.estimada) - 5), hi = ceil(max(x.real, x.estimada) + 5)
        return Canvas { g, s in
            func p(_ a: Double) -> CGFloat { CGFloat((a - lo) / (hi - lo)) * s.width }
            g.fill(Path(roundedRect: CGRect(x: 0, y: 12, width: s.width, height: 12), cornerRadius: 6), with: .color(.pista))
            g.fill(Path(roundedRect: CGRect(x: p(x.bajo ?? x.estimada), y: 12, width: p(x.alto ?? x.estimada) - p(x.bajo ?? x.estimada), height: 12), cornerRadius: 6), with: .color(.edad.opacity(0.42)))
            g.fill(Path(ellipseIn: CGRect(x: p(x.estimada) - 11.5, y: 6.5, width: 23, height: 23)), with: .color(.tarjeta))
            g.fill(Path(ellipseIn: CGRect(x: p(x.estimada) - 8.5, y: 9.5, width: 17, height: 17)), with: .color(.edad))
            g.fill(Path(roundedRect: CGRect(x: p(x.real) - 1.5, y: 4, width: 3, height: 28), cornerRadius: 1.5), with: .color(.primary))
            g.draw(Text(F.n(lo)).font(.caption).foregroundColor(.sub), at: CGPoint(x: 8, y: 48))
            g.draw(Text("Real: \(F.n(floor(x.real)))").font(.footnote.weight(.semibold)), at: CGPoint(x: p(x.real), y: 48))
            g.draw(Text(F.n(hi)).font(.caption).foregroundColor(.sub), at: CGPoint(x: s.width - 8, y: 48))
        }
        .accessibilityHidden(true)
    }
}

/// Barra que crece desde el centro, hacia un lado u otro.
struct Balanza: View {
    var n: String, d: String, v: String, u: String, f: Double, c: Color, ultima = false
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(n).font(.callout.weight(.semibold))
                        if !d.isEmpty { Text(d).nota() }
                    }
                    Spacer()
                    Numero(v, u, 20, c)
                }
                GeometryReader { g in
                    let w = g.size.width, l = w / 2 * abs(f).entre(0, 1)
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.pista).frame(height: 7)
                        Capsule().fill(c).frame(width: l, height: 7).offset(x: f < 0 ? w / 2 - l : w / 2)
                        Capsule().fill(Color.primary).frame(width: 2, height: 13).offset(x: w / 2 - 1)
                    }
                }
                .frame(height: 13).accessibilityHidden(true)
            }
            .padding(.vertical, 11)
            if !ultima { Raya() }
        }
        .accessibilityElement(children: .combine)
    }
}
