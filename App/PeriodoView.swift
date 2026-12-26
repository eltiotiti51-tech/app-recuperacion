import SwiftUI

/// Esfuerzo de una semana, un mes, seis meses o un año.
struct PeriodoView: View {
    @EnvironmentObject var e: Estado
    let p: Periodo

    var body: some View {
        let cargas = e.cargas
        Explorar(p: p, primero: cargas.first { $0.esfuerzo != nil }?.dia, promedio: "PROMEDIO DIARIO", uno: "ESFUERZO",
                 valores: Dictionary(cargas.compactMap { d in d.esfuerzo.map { (d.dia, $0) } }, uniquingKeysWith: { _, y in y }),
                 estilo: EstiloGrafico(techo: 21, marcas: [0.0, 7, 14, 21].map { ($0, F.n($0)) }) { _ in .esf },
                 leyendo: e.leyendoAntiguos) { v in
            Numero(v.map { F.n($0, 1) } ?? "--", "de 21", 40)
        } contenido: { atras in
            let x = p.tramo(atras, hoy: e.hoy), b = Balance(x.a, x.b, cargas)
            if b.entrenamientos.isEmpty {
                SinDatos(t: "No hay entrenamientos en estas fechas.")
            } else if p == .semana {
                zonas(b); lista(b); resumen(b, atras)
            } else {
                resumen(b, atras); zonas(b); lista(b)
            }
        }
    }

    @ViewBuilder private func resumen(_ b: Balance, _ atras: Int) -> some View {
        Titulo("Resumen")
        Rejilla {
            Dato("Entrenamientos", "\(b.entrenamientos.count)")
            DatoTiempo("Tiempo", b.minutos)
            if b.tonelaje > 0 { Dato("Tonelaje", F.miles(b.tonelaje), "kg") }
            if b.km > 0 { Dato("Distancia", F.n(b.km, b.km < 100 ? 1 : 0), "km") }
        }
        .tarjeta()
        if let t = Balance.tendencia(p, atras, hoy: e.hoy, e.cargas, e.registro) { Tendencia(sube: t.sube, c: t.sube ? .rec : .coach, t: t.texto) }
    }

    @ViewBuilder private func zonas(_ b: Balance) -> some View {
        if b.zonas.reduce(0, +) >= 1 {
            Titulo("Zonas al entrenar")
            VStack(spacing: 11) {
                ZonasBarra(z: b.zonas).frame(height: 14)
                HStack(alignment: .top, spacing: 4) {
                    ForEach(0..<5, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Zona \(i + 1)").font(.caption.weight(.semibold)).foregroundColor(ZonaPulso.color(i))
                            Text(F.breve(b.zonas[i])).font(.system(.footnote, design: .rounded).weight(.semibold))
                        }
                        .lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .tarjeta()
        }
    }

    @ViewBuilder private func lista(_ b: Balance) -> some View {
        HStack(alignment: .lastTextBaseline) {
            Titulo("Entrenamientos")
            Spacer()
            NavigationLink(value: Ruta.entrenamientos) { Text("Ver todo").font(.callout).foregroundColor(.coach) }.padding(.trailing, 6)
        }
        ListaActividades(q: Array(b.entrenamientos.prefix(5)), fecha: p == .semana ? .semana : .corta)
    }
}
