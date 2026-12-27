import SwiftUI

/// El ⓘ que abre cómo se calcula algo.
struct Info: View {
    let f: Ficha
    /// Para mostrar el día arriba de la ficha de Recuperación.
    var dia: ResumenDia?
    var influencias: [Influencia] = []
    @State private var abierta = false
    init(_ f: Ficha, dia: ResumenDia? = nil, influencias: [Influencia] = []) { (self.f, self.dia, self.influencias) = (f, dia, influencias) }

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
        .sheet(isPresented: $abierta) { FichaView(f: f, dia: dia, influencias: influencias) }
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
    var influencias: [Influencia] = []
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            contenido
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
        }
    }

    /// "-influencia cafeina" abre directo esa explicación, para las capturas de prueba.
    private var contenido: FichaContenido {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-influencia"), i + 1 < a.count, let x = influencias.first(where: { $0.id == a[i + 1] }) { return FichaContenido(f: x.ficha, elegida: x) }
        return FichaContenido(f: f, dia: a.contains("-sinCirculo") ? nil : dia, influencias: influencias)
    }
}

struct FichaContenido: View {
    let f: Ficha
    var dia: ResumenDia?
    var influencias: [Influencia] = []
    /// La influencia que se tocó, para mostrar la de ayer arriba.
    var elegida: Influencia?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let dia, dia.recuperacion != nil, dia.aportes?.isEmpty == false { AportesView(d: dia) }
                if !influencias.isEmpty { PudoInfluir(q: influencias) }
                if let x = elegida { DeAyer(x: x) }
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
    }

    private func seccion(_ t: String) -> some View { Text(t).font(.headline).padding(.top, 12).padding(.horizontal, 4).accessibilityAddTraits(.isHeader) }
}

/// Lo de ayer que pudo mover la recuperación. Cada fila abre su explicación.
private struct PudoInfluir: View {
    let q: [Influencia]
    var body: some View {
        Text("Qué pudo influir").font(.headline).padding(.top, 12).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
        VStack(spacing: 0) {
            ForEach(q) { x in
                NavigationLink { FichaContenido(f: x.ficha, elegida: x) } label: {
                    HStack(spacing: 12) {
                        x.insignia
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(x.nombre).font(.callout.weight(.semibold)).foregroundColor(.primary)
                                Spacer(minLength: 6)
                                Text(x.valor).font(.subheadline.weight(.semibold)).foregroundColor(.primary)
                            }
                            Text(x.texto).font(.subheadline).foregroundColor(.sub).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.sub)
                    }
                    .padding(.vertical, 12).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if x.id != q.last?.id { Raya() }
            }
        }
        .lista()
        Text("No suman ni restan puntos aparte: su efecto ya está en tu HRV, tu pulso y tu sueño.").nota().padding(.horizontal, 4).padding(.bottom, 8)
    }
}

private struct DeAyer: View {
    let x: Influencia
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                x.insignia
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(x.tipo == .dormir ? "Anoche" : "Ayer"): \(x.valor.lowercased())").font(.callout.weight(.semibold))
                    Text(x.texto).font(.subheadline).foregroundColor(.sub)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            if !x.noches.isEmpty {
                Raya()
                Text("En tus noches").font(.subheadline.weight(.semibold))
                Text(x.noches).font(.subheadline).foregroundColor(.sub).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).tarjeta()
    }
}

private extension Influencia {
    @ViewBuilder var insignia: some View {
        switch tipo {
        case .alcohol: Habito.alcohol.insignia
        case .cafeina: Habito.cafeina.insignia
        case .dormir: Habito.salida.insignia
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
