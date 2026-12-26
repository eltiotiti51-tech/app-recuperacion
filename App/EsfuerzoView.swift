import SwiftUI

struct EsfuerzoView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("vistaEsfuerzo") private var vista = Parte.esfuerzo.inicial
    @State private var periodo: Periodo = {
        // "-periodo mes" es para las capturas de prueba.
        let a = ProcessInfo.processInfo.arguments
        return a.firstIndex(of: "-periodo").flatMap { $0 + 1 < a.count ? Periodo(rawValue: a[$0 + 1]) : nil } ?? .dia
    }()

    var body: some View {
        Pantalla(t: "Esfuerzo") {
            Picker("Período", selection: $periodo) {
                ForEach(Periodo.allCases) { Text($0.letra).accessibilityLabel($0.nombre).tag($0) }
            }
            .pickerStyle(.segmented).padding(.vertical, 4)
            if periodo == .dia {
                if let r = e.resultado, let d = e.dia { hoy(r, d) }
            } else {
                PeriodoView(p: periodo).id(periodo)
            }
        }
        .task(id: e.resultado?.calculado) { await e.cargarAntiguos() }
    }

    @ViewBuilder private func hoy(_ r: Resultado, _ d: ResumenDia) -> some View {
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
            Text("Hasta las \(F.hora(r.calculado))").nota()
        }
        .tarjeta()
        Titulo("Zonas de hoy")
        VStack(alignment: .leading, spacing: 12) {
            ZonasLista(z: d.zonas, maximo: r.pulsoMaximo)
            Text("Cuenta todo el día, no solo lo que entrenaste.").nota()
        }
        .tarjeta()
        if !d.actividades.isEmpty {
            Titulo("Entrenamientos")
            ListaActividades(q: d.actividades, fecha: .hora)
        }
        hevy(d)
        VStack(spacing: 0) {
            Fila(n: "Tiempo de fuerza", v: F.duracion(d.minutosFuerza))
            Fila(n: "Pasos", v: F.miles(d.pasos))
            Fila(n: "Energía activa", v: F.miles(d.energia), u: "kcal")
            Fila(n: "VO₂ máx.", v: r.vo2.map { F.n($0, 1) } ?? "--", u: "ml/kg/min", d: r.vo2Cambio.map { abs($0) < 0.5 ? "Estable en 3 meses" : "\($0 > 0 ? "Subió" : "Bajó") \(F.n(abs($0), 1)) en 3 meses" } ?? "", ultima: true)
        }
        .lista()
    }

    @ViewBuilder private func hevy(_ d: ResumenDia) -> some View {
        if let s = e.sesiones.last(where: { Cal.dia($0.a) == e.hoy }) {
            let t = s.tonelaje(e.registro), ant = Hevy.anterior(s, e.sesiones)
            VStack(alignment: .leading, spacing: 10) {
                Cabecera(icono: "dumbbell.fill", t: "Tonelaje", c: .esf, extra: "Hoy, desde Hevy", flecha: false)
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
        } else if e.sesiones.isEmpty {
            Vacio(icono: "dumbbell", t: "Carga tus entrenamientos de Hevy", d: "En Hevy exporta tus entrenamientos y, en la hoja de compartir, elige esta app.", c: .esf)
        }
    }
}
