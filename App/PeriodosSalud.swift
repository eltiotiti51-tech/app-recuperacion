import SwiftUI

// MARK: Sueño

struct PeriodoSueno: View {
    @EnvironmentObject var e: Estado
    let p: Periodo

    /// En semana y mes, de qué hora a qué hora. En más tiempo, cuántas horas.
    private func estilo(_ dias: [ResumenDia]) -> EstiloGrafico {
        guard p == .semana || p == .mes else {
            return EstiloGrafico(techo: 720, marcas: [0.0, 240, 480, 720].map { ($0, "\(Int($0) / 60) h") }, leer: { F.duracion($0) }) { _ in .sue }
        }
        var t: [Dia: (a: Double, b: Double, cortes: [(a: Double, b: Double)])] = [:]
        for d in dias {
            guard let n = d.noche else { continue }
            t[d.dia] = (Cal.minutosNoche(n.a, d.dia), Cal.minutosNoche(n.b, d.dia), n.despierto.map { (Cal.minutosNoche($0.a, d.dia), Cal.minutosNoche($0.b, d.dia)) })
        }
        // El eje es el mismo en todas las semanas, para poder compararlas. Una noche muy rara no lo estira.
        let x = t.values.map(\.a), y = t.values.map(\.b)
        let lo = min(300, (Est.percentil(x, 0.03) / 60).rounded(.down) * 60 - 30), hi = max(lo + 600, (Est.percentil(y, 0.97) / 60).rounded(.up) * 60 + 30)
        for (d, v) in t { t[d] = (max(lo, v.a), min(hi, v.b), v.cortes) }
        let marcas = stride(from: 120.0, through: 1440, by: 240).filter { $0 >= lo && $0 <= hi }.map { (v: $0, t: F.horaExacta($0)) }
        return EstiloGrafico(techo: hi, piso: lo, marcas: marcas, tramos: t, leer: { F.duracion($0) }) { _ in .sue }
    }

    var body: some View {
        let dias = e.dias
        Explorar(p: p, primero: dias.first { $0.noche != nil }?.dia, promedio: "PROMEDIO POR NOCHE", uno: "DORMISTE",
                 valores: Dictionary(dias.compactMap { d in d.noche.map { (d.dia, $0.minutos) } }, uniquingKeysWith: { _, y in y }),
                 estilo: estilo(dias), antiguos: true,
                 pie: { c in c.a == c.b ? dias.first { $0.dia == c.a }?.noche.map { "\(F.hora($0.a)) a \(F.hora($0.b))" } : nil }) { v in
            if let v { Tiempo(m: v, t: 40) } else { Numero("--", "", 40) }
        } contenido: { atras in
            let t = p.tramo(atras, hoy: e.hoy), b = BalanceSueno(t.a, t.b, dias)
            if b.noches.isEmpty {
                SinDatos(t: "No hay noches registradas en estas fechas.")
            } else {
                Titulo("Promedios")
                Rejilla {
                    Dato("Puntaje", F.n(b.puntaje), "de 100")
                    DatoTiempo(b.saldo < 0 ? "Bajo tu meta" : "Sobre tu meta", abs(b.saldo))
                    Dato("Te dormiste", F.horaExacta(b.dormir))
                    Dato("Despertaste", F.horaExacta(b.despertar))
                }
                .tarjeta()
                if let x = BalanceSueno.tendencia(p, atras, hoy: e.hoy, dias) { Tendencia(sube: x.sube, c: x.sube ? .rec : .coach, t: x.texto) }
                HStack(alignment: .lastTextBaseline) {
                    Titulo("Noches")
                    Spacer()
                    NavigationLink(value: Ruta.noches) { Text("Ver todo").font(.callout).foregroundColor(.coach) }.padding(.trailing, 6)
                }
                ListaNoches(q: Array(b.noches.prefix(7)), semana: p == .semana)
            }
        }
    }
}

struct ListaNoches: View {
    let q: [(dia: Dia, n: Noche)], semana: Bool
    var body: some View {
        VStack(spacing: 0) {
            ForEach(q, id: \.dia) { x in
                NavigationLink(value: NocheDe(dia: x.dia)) {
                    HStack(spacing: 13) {
                        Icono(n: "moon.fill", c: .sue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(semana ? F.semana[F.diaSemana(x.dia)] : F.corto(x.dia)).font(.callout.weight(.semibold)).foregroundColor(.primary)
                            Text("\(F.hora(x.n.a)) a \(F.hora(x.n.b)) · \(F.breve(x.n.minutos))").font(.footnote).foregroundColor(.sub).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Numero(F.n(x.n.puntaje), "", 20, .sue)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundColor(.sub)
                    }
                    .padding(.vertical, 11).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine)
                if x.dia != q.last?.dia { Raya().padding(.leading, 53) }
            }
        }
        .lista()
    }
}

/// Todas las noches, por mes.
struct NochesView: View {
    @EnvironmentObject var e: Estado
    var body: some View {
        let q = Dictionary(grouping: BalanceSueno(0, e.hoy, e.dias).noches) { Periodo.mes($0.dia) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(q.keys.sorted(by: >), id: \.self) { m in
                    Titulo(F.rango(m, Cal.sumar(Periodo.mes(m, 1), -1)))
                    ListaNoches(q: q[m]!, semana: false)
                }
                if e.leyendoPasados { HStack(spacing: 8) { ProgressView(); Text("Leyendo las más antiguas").nota() } }
            }
            .padding(.horizontal, 16).padding(.bottom, 32)
        }
        .background(Color.fondo.ignoresSafeArea())
        .navigationTitle("Noches").navigationBarTitleDisplayMode(.inline)
        .task { await e.cargarPasados() }
    }
}

// MARK: Recuperación

struct PeriodoRecuperacion: View {
    @EnvironmentObject var e: Estado
    let p: Periodo

    var body: some View {
        let dias = e.dias
        Explorar(p: p, primero: dias.first { $0.recuperacion != nil }?.dia, promedio: "PROMEDIO", uno: "RECUPERACIÓN",
                 valores: Dictionary(dias.compactMap { d in d.recuperacion.map { (d.dia, $0) } }, uniquingKeysWith: { _, y in y }),
                 estilo: EstiloGrafico(techo: 100, marcas: [0.0, 34, 67, 100].map { ($0, F.n($0)) }) { .recuperacion($0) }, antiguos: true) { v in
            Numero(v.map { F.n($0) } ?? "--", "%", 40, v.map { Color.recuperacion($0.rounded()) } ?? Color.primary)
        } contenido: { atras in
            let t = p.tramo(atras, hoy: e.hoy), b = BalanceRecuperacion(t.a, t.b, dias)
            if b.promedio == nil {
                SinDatos(t: "No hay recuperación en estas fechas. Aparece al dormir con el reloj o hacer Respirar al despertar.")
            } else {
                Titulo("Cómo amaneciste")
                Reparto(q: zip(["Buena", "Media", "Baja"], zip(b.niveles, [Color.rec, .ojo, .mal])).map { n, x in (n, Double(x.0), "\(x.0) \(x.0 == 1 ? "día" : "días")", x.1) }).tarjeta()
                Titulo("Promedios")
                Rejilla {
                    if let x = b.hrv { Dato("HRV", F.n(x), "ms", .rec) }
                    if let x = b.reposo { Dato("Pulso en reposo", F.n(x), "lpm", .edad) }
                    if let x = b.sueno { DatoTiempo("Sueño", x) }
                    if let x = b.mejor { Dato("Mejor día", F.n(x.v), "%, \(F.corto(x.dia))") }
                }
                .tarjeta()
                if let x = BalanceRecuperacion.tendencia(p, atras, hoy: e.hoy, dias) { Tendencia(sube: x.sube, c: x.bueno ? .rec : .coach, t: x.texto) }
            }
        }
    }
}

// MARK: Estrés

struct PeriodoEstres: View {
    @EnvironmentObject var e: Estado
    let p: Periodo

    var body: some View {
        let dias = e.dias
        Explorar(p: p, primero: dias.first { $0.estresMedio != nil }?.dia, promedio: "PROMEDIO DIARIO", uno: "ESTRÉS",
                 valores: Dictionary(dias.compactMap { d in d.estresMedio.map { (d.dia, $0) } }, uniquingKeysWith: { _, y in y }),
                 estilo: EstiloGrafico(techo: 3, marcas: [0.0, 1, 2, 3].map { ($0, F.n($0)) }) { _ in .ten }, antiguos: true) { v in
            Numero(v.map { F.n($0, 1) } ?? "--", "de 3", 40)
        } contenido: { atras in
            let t = p.tramo(atras, hoy: e.hoy), b = BalanceEstres(t.a, t.b, dias)
            if b.promedio == nil {
                SinDatos(t: "No hay estrés calculado en estas fechas. Necesita al menos 3 días anteriores con el reloj puesto.")
            } else {
                Titulo("Cómo se repartió")
                VStack(alignment: .leading, spacing: 11) {
                    Reparto(q: zip(["Bajo", "Medio", "Alto"], zip(b.minutos, [0.35, 0.65, 1])).map { n, x in (n, x.0, F.breve(x.0), Color.ten.opacity(x.1)) })
                    Text("Promedio por día. Solo ratos despierto y quieto, con el reloj puesto.").nota()
                }
                .tarjeta()
                Titulo("A qué hora sube")
                VStack(alignment: .leading, spacing: 10) {
                    if b.dias >= BalanceEstres.diasHoras { HorasEstres(h: b.horas, punta: b.punta).frame(height: 104) }
                    Text(b.punta.map { "Tu punto más alto suele ser entre las \($0) y las \($0 + 2) h." }
                         ?? (b.dias < BalanceEstres.diasHoras ? "Aparece con \(BalanceEstres.diasHoras) días de reloj puesto en este período. Van \(b.dias)." : "No hay una hora que destaque.")).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                .tarjeta()
                if let x = BalanceEstres.tendencia(p, atras, hoy: e.hoy, dias) { Tendencia(sube: x.sube, c: x.sube ? .coach : .rec, t: x.texto) }
            }
        }
    }
}

struct HorasEstres: View {
    let h: [Double?], punta: Int?
    var body: some View {
        Canvas { g, s in
            let w = s.width / 24, base = s.height - 18, techo = max(1.5, h.compactMap { $0 }.max() ?? 0)
            for i in 0..<24 {
                let x = CGFloat(i) * w + w * 0.14, k = w * 0.72
                if let v = h[i] {
                    let alto = max(4, CGFloat(v / techo) * (base - 4)), viva = punta.map { i == $0 || i == $0 + 1 } ?? false
                    g.fill(Path(roundedRect: CGRect(x: x, y: base - alto, width: k, height: alto), cornerRadius: min(4, k * 0.35)), with: .color(.ten.opacity(viva ? 1 : 0.45)))
                } else { g.fill(Path(roundedRect: CGRect(x: x, y: base - 3, width: k, height: 3), cornerRadius: 1.5), with: .color(.pista)) }
                if i % 6 == 0 { g.draw(Text(String(format: "%02d", i)).font(.caption).foregroundColor(.sub), at: CGPoint(x: CGFloat(i) * w, y: s.height - 6), anchor: .leading) }
            }
        }
        .accessibilityElement().accessibilityLabel("Estrés promedio por hora")
        .accessibilityValue(h.enumerated().compactMap { i, v in v.map { "\(i) horas: \(F.n($0, 1))" } }.joined(separator: ", "))
    }
}
