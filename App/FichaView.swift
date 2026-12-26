import SwiftUI

/// El ⓘ que abre cómo se calcula algo.
struct Info: View {
    let f: Ficha
    /// Para mostrar el día arriba de la ficha de Recuperación.
    var dia: ResumenDia?
    @State private var abierta = false
    init(_ f: Ficha, dia: ResumenDia? = nil) { (self.f, self.dia) = (f, dia) }

    /// "-ficha edad" es para las capturas de prueba.
    private static let inicial: String? = {
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-ficha").flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
    }()

    var body: some View {
        Button { abierta = true } label: {
            Image(systemName: "info.circle").font(.system(size: 19)).foregroundColor(.coach).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cómo se calcula: \(f.titulo)")
        .sheet(isPresented: $abierta) { FichaView(f: f, dia: dia) }
        .onAppear { if Info.inicial == f.id { abierta = true } }
    }
}

/// Título con su ⓘ al lado.
struct TituloInfo: View {
    let t: String, f: Ficha
    init(_ t: String, _ f: Ficha) { (self.t, self.f) = (t, f) }
    var body: some View {
        HStack(alignment: .center, spacing: 0) { Titulo(t); Spacer(); Info(f).padding(.top, 12) }.frame(height: 48)
    }
}

struct FichaView: View {
    let f: Ficha
    var dia: ResumenDia?
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let dia, let r = dia.recuperacion, let q = dia.aportes, !q.isEmpty { AportesView(q: q, r: r) }
                    Text(f.resumen).font(.body).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                    seccion("Cómo se calcula")
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(f.pasos, id: \.self) { p in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.titulo).font(.callout.weight(.semibold))
                                Text(p.texto).font(.subheadline).foregroundColor(.sub)
                            }
                            .fixedSize(horizontal: false, vertical: true).padding(.vertical, 12)
                            .accessibilityElement(children: .combine)
                            if p != f.pasos.last { Raya() }
                        }
                    }
                    .lista()
                    if !f.estudios.isEmpty {
                        seccion("Estudios")
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(f.estudios, id: \.self) { x in
                                if let u = URL(string: x.url) {
                                    Link(destination: u) {
                                        HStack(spacing: 10) {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(x.autores).font(.callout.weight(.semibold)).foregroundColor(.primary)
                                                Text(x.que).font(.subheadline).foregroundColor(.sub).multilineTextAlignment(.leading)
                                            }
                                            Spacer(minLength: 4)
                                            Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)).foregroundColor(.coach)
                                        }
                                        .fixedSize(horizontal: false, vertical: true).padding(.vertical, 12).contentShape(Rectangle())
                                    }
                                    if x != f.estudios.last { Raya() }
                                }
                            }
                        }
                        .lista()
                    }
                    seccion("Lo que decide Zenit")
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Criterio propio").font(.caption.weight(.semibold)).foregroundColor(.esf).padding(.horizontal, 8).padding(.vertical, 4).background(Color.esf.opacity(0.16), in: RoundedRectangle(cornerRadius: 7))
                        Text(f.propio).font(.subheadline).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true)
                    }
                    .tarjeta()
                    if !f.limites.isEmpty {
                        seccion("Límites")
                        Text(f.limites).font(.subheadline).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 32).padding(.top, 4)
            }
            .background(Color.fondo.ignoresSafeArea())
            .navigationTitle(f.titulo).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
        }
    }

    private func seccion(_ t: String) -> some View { Text(t).font(.headline).padding(.top, 12).padding(.horizontal, 4).accessibilityAddTraits(.isHeader) }
}

// MARK: Recuperación por partes

struct AportesView: View {
    let q: [Aporte], r: Double
    @AppStorage("vistaAportes") private var pasos = false

    static func color(_ n: String) -> Color { n == "HRV" ? .rec : n == "Sueño" ? .sue : .edad }

    var body: some View {
        let e = Aportes.enteros(q, recuperacion: r), normal = Int(Aportes.normal.rounded())
        Picker("Vista", selection: $pasos) { Text("Círculo").tag(false); Text("Paso a paso").tag(true) }.pickerStyle(.segmented)
        if pasos {
            Cascada(q: q, e: e, normal: normal, r: r).tarjeta()
        } else {
            VStack(spacing: 10) {
                AnilloAportes(q: q) { Centro(F.n(r), "%", Textos.nivel(recuperacion: r), t: 50, c: .recuperacion(r)) }.frame(maxWidth: .infinity)
                Text("El largo de cada arco es cuánto pesa. La parte llena, qué tan bien amaneciste en eso.").nota().multilineTextAlignment(.center)
            }
            .tarjeta()
            VStack(spacing: 0) {
                ForEach(q.indices, id: \.self) { i in
                    HStack(spacing: 12) {
                        Circle().fill(AportesView.color(q[i].nombre)).frame(width: 11, height: 11)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(q[i].nombre).font(.callout.weight(.semibold))
                            Text("Pesa \(F.n(q[i].peso * 100)) %").nota()
                        }
                        Spacer()
                        Numero(F.signo(Double(e[i])), "", 21, e[i] == 0 ? .sub : e[i] > 0 ? .rec : .esf)
                    }
                    .padding(.vertical, 11).accessibilityElement(children: .combine)
                    if i < q.count - 1 { Raya() }
                }
            }
            .lista()
            Text("Un día normal tuyo da \(normal). Hoy: \(([String(normal)] + e.map { $0 < 0 ? "− \(-$0)" : "+ \($0)" }).joined(separator: " ")) = \(F.n(r)).").nota().padding(.horizontal, 4)
        }
    }
}

struct AnilloAportes<C: View>: View {
    let q: [Aporte]
    @ViewBuilder var centro: C
    private struct Tramo: Identifiable { let id: Int; let a: Double; let b: Double; let lleno: Double; let c: Color }

    private var tramos: [Tramo] {
        var a = 0.0
        return q.enumerated().map { i, x in
            defer { a += x.peso }
            let hueco = q.count > 1 ? 0.026 : 0, ini = a + hueco, fin = a + x.peso - hueco
            return Tramo(id: i, a: ini, b: fin, lleno: ini + (fin - ini) * x.nivel.entre(0.02, 1), c: AportesView.color(x.nombre))
        }
    }

    var body: some View {
        ZStack {
            ForEach(tramos) { t in
                Circle().trim(from: t.a, to: t.b).stroke(t.c.opacity(0.22), style: StrokeStyle(lineWidth: 22, lineCap: .round))
                Circle().trim(from: t.a, to: t.lleno).stroke(t.c, style: StrokeStyle(lineWidth: 22, lineCap: .round))
            }
            .rotationEffect(.degrees(-90)).padding(11)
            centro
        }
        .frame(width: 216, height: 216)
        .accessibilityElement(children: .combine)
    }
}

/// Parte de un día normal y va sumando y restando hasta el puntaje.
struct Cascada: View {
    let q: [Aporte], e: [Int], normal: Int, r: Double

    var body: some View {
        var filas: [(n: String, a: Double, b: Double, t: String, c: Color)] = [("Un día normal tuyo", 0, Double(normal), "\(normal)", .sub)], v = Double(normal)
        for (x, k) in zip(q, e) {
            filas.append((x.nombre, min(v, v + Double(k)), max(v, v + Double(k)), F.signo(Double(k)), AportesView.color(x.nombre)))
            v += Double(k)
        }
        filas.append(("Hoy", 0, r, F.n(r) + " %", .recuperacion(r)))
        // Si nada baja de 30, la escala parte ahí para que se noten los cambios.
        let bajo = filas.dropFirst().dropLast().map(\.a).min() ?? 0, piso = min(bajo, r) > 40 ? 30.0 : 0
        return VStack(alignment: .leading, spacing: 13) {
            ForEach(filas.indices, id: \.self) { i in
                let f = filas[i]
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text(f.n).font(.subheadline.weight(.medium)); Spacer(); Text(f.t).font(.system(i == filas.count - 1 ? .title3 : .callout, design: .rounded).weight(.semibold)).foregroundColor(i == filas.count - 1 ? f.c : .primary) }
                    GeometryReader { g in
                        let w = g.size.width, x = { (p: Double) in CGFloat((max(piso, p) - piso) / (100 - piso)) * w }
                        Capsule().fill(Color.pista)
                        RoundedRectangle(cornerRadius: 6).fill(f.c).frame(width: max(4, x(f.b) - x(f.a))).offset(x: x(f.a))
                    }
                    .frame(height: 12)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: Estado de los datos

struct DatosView: View {
    @EnvironmentObject var e: Estado
    var body: some View {
        Pantalla(t: "Tus datos", sub: "Qué llegó hoy y qué falta") {
            let q = e.estadoDatos
            if q.isEmpty {
                Vacio(icono: "tray", t: "Todavía no hay datos de hoy", d: "Desbloquea el iPhone y toca Revisar ahora.", c: .coach)
            } else {
                VStack(spacing: 0) {
                    ForEach(q) { x in
                        HStack(alignment: .top, spacing: 13) {
                            Icono(n: x.icono, c: x.estado == .falta ? .esf : .rec)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(x.nombre).font(.callout.weight(.semibold))
                                Text(x.detalle).font(.subheadline).foregroundColor(.sub)
                                if !x.consejo.isEmpty { Text(x.consejo).font(.subheadline).padding(.top, 3) }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            Image(systemName: x.estado == .falta ? "exclamationmark.circle" : "checkmark.circle.fill").foregroundColor(x.estado == .falta ? .esf : .rec).padding(.top, 10)
                                .accessibilityLabel(x.estado == .falta ? "Falta" : "Listo")
                        }
                        .padding(.vertical, 12).accessibilityElement(children: .combine)
                        if x.id != q.last?.id { Raya() }
                    }
                }
                .lista()
            }
            Button(e.cargando ? "Leyendo Salud" : "Revisar ahora") { Task { await e.actualizar(forzar: true) } }.buttonStyle(BotonAncho(c: .coach)).disabled(e.cargando)
            Text("Zenit vuelve a leer Salud cada vez que la abres y, cuando el iPhone lo permite, también en segundo plano. Si Salud no calculó tu noche o tu pulso en reposo, los calcula con el pulso que guardó tu reloj.").nota().padding(.horizontal, 4)
        }
    }
}
