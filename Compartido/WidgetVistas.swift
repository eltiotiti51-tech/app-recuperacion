import SwiftUI

/// Un dato listo para dibujar en un widget.
struct Lectura {
    var texto = "--", unidad = "", palabra = ""
    var f: Double?
    var marca: Double?, colorMarca: Color = .coach, sigue = false
    var banda: ClosedRange<Double>?
    var giro = 360.0, tenue: Double?
    var color: (Double) -> Color
    var colorPalabra: Color

    init(_ p: Parte, _ r: Resultado, _ d: ResumenDia?) {
        color = { _ in p.color }
        colorPalabra = p.color
        switch p {
        case .recuperacion:
            unidad = "%"
            marca = r.promedio.map { $0 / 100 }
            if let v = d?.recuperacion {
                (texto, palabra, f) = (F.n(v), Textos.nivel(recuperacion: v), v / 100)
                color = { _ in .recuperacion(v) }
                colorPalabra = .recuperacion(v)
            }
        case .sueno:
            if let n = d?.noche { (texto, palabra, f) = (F.n(n.puntaje), F.duracion(n.minutos), n.puntaje / 100) }
        case .esfuerzo:
            banda = d?.meta.map { $0.bajo / 21...max($0.bajo, $0.alto) / 21 }
            if let v = d?.esfuerzo { (texto, palabra, f) = (F.n(v, 1), Textos.nivel(esfuerzo: v), v / 21) }
        case .estres:
            (giro, tenue, sigue, colorMarca, color) = (230, 0.45, true, .primary, { Color.logo($0) })
            if let v = d?.ultimoEstres?.valor {
                (texto, palabra, f) = (F.n(v, 1), Textos.nivel(estres: v), v / 3)
                colorPalabra = Color.logo(v / 3)
            }
        case .edad:
            (giro, colorMarca) = (250, .primary)
            if let x = r.edad {
                let lo = floor(min(x.real, x.estimada) - 5), hi = ceil(max(x.real, x.estimada) + 5)
                func q(_ a: Double) -> Double { ((a - lo) / (hi - lo)).entre(0, 1) }
                (texto, palabra, f, marca, banda) = (F.n(x.estimada, 1), "años", q(x.estimada), q(x.real), q(x.estimada - 3)...q(x.estimada + 3))
            }
        }
    }
}

/// El círculo de la app, sin animación: los widgets se dibujan una sola vez.
/// `plano`: un solo color, para la pantalla de bloqueo y los íconos teñidos.
struct Anillo<C: View>: View {
    let l: Lectura
    let lado: CGFloat
    var plano = false
    var conMarca = true
    @ViewBuilder var centro: C

    var body: some View {
        let alto = l.giro >= 360 ? lado : lado * CGFloat(0.5 + 0.5 * cos((360 - l.giro) / 2 * .pi / 180)) + 4
        let lleno = l.f ?? 0
        ZStack(alignment: .top) {
            Rayas(lleno: lleno, banda: plano ? nil : l.banda, marca: !conMarca || (plano && !l.sigue) ? nil : l.sigue ? l.f : l.marca, colorMarca: plano ? .primary : l.colorMarca, giro: l.giro,
                  tenue: plano ? 0.28 : l.tenue, color: plano ? { _ in .primary } : l.color)
                .frame(width: lado, height: lado)
            centro.frame(width: lado * 0.7, height: lado)
        }
        .frame(width: lado, height: alto, alignment: .top)
    }
}

private struct Encabezado: View {
    let p: Parte
    var extra = ""
    var plano = false
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: p.icono).font(.system(size: 12, weight: .semibold))
            Text(p.nombre).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if !extra.isEmpty { Text(extra).font(.system(size: 12)).foregroundColor(plano ? .primary : .sub).lineLimit(1) }
        }
        .foregroundColor(plano ? .primary : p.color)
    }
}

// MARK: Hoy

/// Chico: un dato, solo la forma y el número.
struct WidgetHoy: View {
    let p: Parte
    let x: Foto
    let hoy: Dia
    var plano = false

    private var d: ResumenDia? { x.resultado.dias.last.flatMap { $0.dia == hoy ? $0 : nil } }

    var body: some View {
        let l = Lectura(p, x.resultado, d)
        VStack(alignment: .leading, spacing: 0) {
            Encabezado(p: p, plano: plano)
            Spacer(minLength: 0)
            if p != .edad && d == nil {
                Text("Abre Zenit para ver hoy").font(.system(size: 14, weight: .semibold)).foregroundColor(plano ? .primary : .sub).frame(maxWidth: .infinity).multilineTextAlignment(.center)
            } else if x.vista(p) == .circulo || plano {
                Anillo(l: l, lado: l.giro < 360 ? 98 : 90, plano: plano) { Numero(l.texto, l.unidad, 25) }.frame(maxWidth: .infinity)
            } else {
                linea(l).frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(p.nombre): \(l.texto) \(l.unidad) \(l.palabra)")
    }

    @ViewBuilder private func linea(_ l: Lectura) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            switch p {
            case .recuperacion:
                Numero(l.texto, l.unidad, 40, l.f == nil ? .sub : l.colorPalabra)
                Regla(pos: (l.f ?? 0) * 100, c: l.colorPalabra, bajo: x.resultado.rangoRecuperacion?.bajo, alto: x.resultado.rangoRecuperacion?.alto, marcas: 27, h: 22)
            case .esfuerzo:
                Numero(l.texto, "", 40)
                Regla(pos: (l.f ?? 0) * 100, c: .esf, bajo: l.banda.map { $0.lowerBound * 100 }, alto: l.banda.map { $0.upperBound * 100 }, marcas: 27, h: 22)
            case .sueno:
                if let n = d?.noche { Tiempo(m: n.minutos, t: 27); Tira(n: n).frame(height: 22) } else { Numero("--", "", 40, .sub) }
            case .estres:
                Numero(l.texto, "de 3", 40)
                EstresMini(p: d?.estres ?? []).frame(height: 40)
            case .edad:
                Numero(l.texto, "años", 40)
                Regla(pos: (l.f ?? 0) * 100, c: .edad, bajo: l.banda.map { $0.lowerBound * 100 }, alto: l.banda.map { $0.upperBound * 100 }, marcas: 27, h: 22)
            }
        }
    }
}

/// Chico: los cuatro datos del día.
struct WidgetCuatro: View {
    let x: Foto
    let hoy: Dia
    var plano = false
    var body: some View {
        let d = x.resultado.dias.last.flatMap { $0.dia == hoy ? $0 : nil }
        VStack(spacing: 9) {
            HStack(spacing: 0) { uno(.recuperacion, d); uno(.sueno, d) }
            HStack(spacing: 0) { uno(.esfuerzo, d); uno(.estres, d) }
        }
    }

    private func uno(_ p: Parte, _ d: ResumenDia?) -> some View {
        let l = Lectura(p, x.resultado, d)
        return Anillo(l: l, lado: 62, plano: plano, conMarca: p == .estres) {
            VStack(spacing: 2) {
                Numero(l.texto, "", 18, l.f == nil ? .sub : .primary)
                Image(systemName: p.icono).font(.system(size: 9, weight: .bold)).foregroundColor(plano ? .primary : p.color)
            }
            .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .top)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(p.nombre): \(l.texto)")
    }
}

// MARK: Semana

struct Columnas: View {
    let dias: [ResumenDia]
    let p: Parte
    let alto: CGFloat
    var plano = false
    var body: some View {
        Semana(dias: dias, alto: alto) { d in
            func c(_ x: Color) -> Color { plano ? .primary : x }
            switch p {
            case .recuperacion: return d.recuperacion.map { ($0 / 100, c(.recuperacion($0))) }
            case .sueno: return d.noche.map { (min(1, $0.minutos / 600), c(.sue)) }
            case .esfuerzo: return d.esfuerzo.map { (min(1, $0 / 18), c(.esf)) }
            case .estres: return d.estresMedio.map { (min(1, $0 / 3), c(.ten)) }
            case .edad: return nil
            }
        }
    }
}

/// Mediano: hoy a la izquierda y los últimos 7 días a la derecha.
struct WidgetSemana: View {
    let p: Parte
    let x: Foto
    let hoy: Dia
    var plano = false

    private var r: Resultado { x.resultado }
    private var dias: [ResumenDia] { Array(r.dias.suffix(7)) }
    private var d: ResumenDia? { r.dias.last.flatMap { $0.dia == hoy ? $0 : nil } }
    private var gris: Color { plano ? .primary : .sub }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Encabezado(p: p, extra: p == .edad ? "6 meses" : "Últimos 7 días", plano: plano)
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    valor
                    ForEach(notas, id: \.self) { Text($0).font(.system(size: 12)).foregroundColor(gris).lineLimit(1).minimumScaleFactor(0.75) }
                }
                .frame(width: 116, alignment: .leading)
                if p == .edad { factores } else { Columnas(dias: dias, p: p, alto: 74, plano: plano) }
            }
            .frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder private var valor: some View {
        switch p {
        case .recuperacion: Numero(d?.recuperacion.map { F.n($0) } ?? "--", "%", 38, d?.recuperacion == nil ? .sub : .primary)
        case .sueno: if let n = d?.noche { Tiempo(m: n.minutos, t: 27) } else { Numero("--", "", 38, .sub) }
        case .esfuerzo: Numero(d?.esfuerzo.map { F.n($0, 1) } ?? "--", "de 21", 38, d?.esfuerzo == nil ? .sub : .primary)
        case .estres: Numero(d?.estresMedio.map { F.n($0, 1) } ?? "--", "de 3", 38, d?.estresMedio == nil ? .sub : .primary)
        case .edad: Numero(r.edad.map { F.n($0.estimada, 1) } ?? "--", "", 38, r.edad == nil ? .sub : .primary)
        }
    }

    private var notas: [String] {
        func media(_ f: (ResumenDia) -> Double?) -> Double? { let v = dias.compactMap(f); return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }
        func mejor(_ f: (ResumenDia) -> Double?) -> String? {
            let v = dias.filter { f($0) != nil }
            return v.count < 2 ? nil : v.max { f($0)! < f($1)! }.map { F.semana[F.diaSemana($0.dia)].lowercased() }
        }
        if d == nil && p != .edad { return ["Abre Zenit para ver hoy"] }
        switch p {
        case .recuperacion: return [media { $0.recuperacion }.map { "Promedio \(F.n($0))\u{00A0}%" }, mejor { $0.recuperacion }.map { "Mejor: \($0)" }].compactMap { $0 }
        case .sueno: return [media { $0.noche?.minutos }.map { "Promedio \(F.duracion($0))" }, d?.noche.map { "Puntaje de hoy: \(F.n($0.puntaje))" }].compactMap { $0 }
        case .esfuerzo:
            let n = dias.filter { $0.actividades.contains { $0.b - $0.a >= 1200 } }.count
            return [media { $0.esfuerzo }.map { "Promedio \(F.n($0, 1))" }, d?.receso != nil ? "En receso" : n == 1 ? "1 entrenamiento" : "\(n) entrenamientos"].compactMap { $0 }
        case .estres: return ["Promedio del día", mejor { $0.estresMedio }.map { "Más alto: \($0)" }].compactMap { $0 }
        case .edad:
            guard let e = r.edad else { return ["Faltan datos"] }
            let x = e.estimada - e.real
            return abs(x) < 0.1 ? ["Igual que tu edad real"] : ["\(F.n(abs(x), 1)) años \(x < 0 ? "menos" : "más")", "que tu edad real"]
        }
    }

    private var factores: some View {
        let q = (r.edad?.factores ?? []).sorted { abs($0.anos) > abs($1.anos) }.prefix(3)
        let tope = max(1, q.map { abs($0.anos) }.max() ?? 1)
        return VStack(spacing: 9) {
            ForEach(q) { f in
                let c: Color = plano ? .primary : f.anos < 0 ? .rec : .esf
                VStack(spacing: 4) {
                    HStack {
                        Text(f.nombre).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        Text(F.signo(f.anos, 1)).foregroundColor(c)
                    }
                    .font(.system(size: 12, weight: .semibold))
                    GeometryReader { g in
                        let w = g.size.width / 2, l = w * abs(f.anos) / tope
                        Capsule().fill(plano ? Color.primary.opacity(0.25) : .pista)
                        Capsule().fill(c).frame(width: max(5, l)).offset(x: f.anos < 0 ? w - l : w)
                    }
                    .frame(height: 6)
                }
            }
        }
    }
}

// MARK: Resumen

/// Grande: recuperación con su semana y los otros tres abajo. `ir` envuelve cada parte para poder tocarla.
struct WidgetResumen<L: View>: View {
    let x: Foto
    let hoy: Dia
    var plano = false
    let ir: (Parte, AnyView) -> L

    var body: some View {
        let r = x.resultado, d = r.dias.last.flatMap { $0.dia == hoy ? $0 : nil }
        VStack(spacing: 0) {
            ir(.recuperacion, AnyView(VStack(spacing: 10) {
                Encabezado(p: .recuperacion, extra: F.semana[F.diaSemana(hoy)] + " \(hoy % 100)", plano: plano)
                HStack(spacing: 16) {
                    let l = Lectura(.recuperacion, r, d)
                    Anillo(l: l, lado: 134, plano: plano) { Centro(l.texto, l.unidad, l.palabra, t: 35, c: plano ? .primary : l.colorPalabra) }
                    Columnas(dias: Array(r.dias.suffix(7)), p: .recuperacion, alto: 84, plano: plano)
                }
            }))
            Rectangle().fill(plano ? Color.primary.opacity(0.25) : .linea).frame(height: 0.5).padding(.vertical, 13)
            HStack(alignment: .top, spacing: 0) {
                ForEach([Parte.sueno, .esfuerzo, .estres]) { p in
                    let l = Lectura(p, r, d)
                    ir(p, AnyView(VStack(spacing: 5) {
                        Anillo(l: l, lado: 82, plano: plano) { Numero(l.texto, "", 22, l.f == nil ? .sub : .primary) }.frame(height: 82, alignment: .top)
                        Text(p.nombre).font(.system(size: 12, weight: .semibold)).foregroundColor(plano ? .primary : p.color)
                    }
                    .frame(maxWidth: .infinity)))
                }
            }
            Spacer(minLength: 6)
            Text(pie(r, d)).font(.system(size: 12)).foregroundColor(plano ? .primary : .sub).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private func pie(_ r: Resultado, _ d: ResumenDia?) -> String {
        if d == nil { return "Abre Zenit para ver hoy" }
        if let m = r.dormirCerca { return "Esta noche, duérmete cerca de las \(F.horaNoche(m))" }
        if let n = x.inicioReceso { return Textos.receso(Receso(desde: n, motivo: d?.receso ?? ""), hoy) }
        return "Actualizado a las \(F.hora(r.calculado))"
    }
}

// MARK: Pantalla de bloqueo

struct BloqueoCirculo: View {
    let p: Parte
    let x: Foto
    let hoy: Dia
    var body: some View {
        let l = Lectura(p, x.resultado, x.resultado.dias.last.flatMap { $0.dia == hoy ? $0 : nil })
        GeometryReader { g in
            let lado = min(g.size.width, g.size.height)
            Anillo(l: l, lado: lado, plano: true) {
                VStack(spacing: 1) {
                    Text(l.texto).font(.system(size: lado * 0.29, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                    Image(systemName: p.icono).font(.system(size: lado * 0.15, weight: .bold))
                }
                .padding(.top, 2)
            }
            .frame(width: g.size.width, height: g.size.height, alignment: l.giro < 360 ? .center : .top)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(p.nombre): \(l.texto) \(l.unidad)")
    }
}

struct BloqueoResumen: View {
    let x: Foto
    let hoy: Dia
    var body: some View {
        let d = x.resultado.dias.last.flatMap { $0.dia == hoy ? $0 : nil }
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill").font(.system(size: 11))
                Text("Recuperación \(d?.recuperacion.map { F.n($0) + "\u{00A0}%" } ?? "--")").font(.system(size: 14, weight: .semibold))
            }
            Text(d?.noche.map { "Dormiste \(F.duracion($0.minutos))" } ?? "Abre Zenit para ver hoy")
            if let m = d?.meta { Text("Meta: \(F.n(m.bajo)) a \(F.n(m.alto))") } else if d?.receso != nil { Text("En receso deportivo") } else if let v = d?.esfuerzo { Text("Esfuerzo \(F.n(v, 1))") }
        }
        .font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
