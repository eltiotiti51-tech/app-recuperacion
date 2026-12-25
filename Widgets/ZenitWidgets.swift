import SwiftUI
import WidgetKit

@main
struct ZenitWidgets: WidgetBundle {
    var body: some Widget {
        TodoWidget()
        RecuperacionWidget()
        SuenoWidget()
        EsfuerzoWidget()
        EstresWidget()
        EdadWidget()
    }
}

struct Entrada: TimelineEntry {
    var date: Date
    var foto: Foto
    var hoy: Dia { Cal.dia(date.timeIntervalSince1970) }
}

struct Proveedor: TimelineProvider {
    func placeholder(in c: Context) -> Entrada { Entrada(date: Date(), foto: Buzon.ejemplo) }
    func getSnapshot(in c: Context, completion: @escaping (Entrada) -> Void) {
        completion(Entrada(date: Date(), foto: c.isPreview ? Buzon.ejemplo : Buzon.leer() ?? Foto(resultado: Resultado())))
    }
    /// La app avisa cuando hay algo nuevo; aquí solo hace falta cambiar de día.
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        let f = Buzon.leer() ?? Foto(resultado: Resultado()), ahora = Date()
        let medianoche = Date(timeIntervalSince1970: Cal.inicio(Cal.sumar(Cal.dia(ahora.timeIntervalSince1970), 1)) + 1)
        completion(Timeline(entries: [Entrada(date: ahora, foto: f), Entrada(date: medianoche, foto: f)], policy: .atEnd))
    }
}

extension Parte {
    var enlace: URL { URL(string: "zenit://\(rawValue)")! }
}

private struct Fondo: ViewModifier {
    func body(content: Content) -> some View { content.containerBackground(for: .widget) { Color.tarjeta } }
}

struct DatoVista: View {
    @Environment(\.widgetFamily) private var familia
    @Environment(\.widgetRenderingMode) private var modo
    let p: Parte
    let e: Entrada
    var body: some View {
        Group {
            switch familia {
            case .systemMedium: WidgetSemana(p: p, x: e.foto, hoy: e.hoy, plano: modo != .fullColor)
            case .accessoryCircular: BloqueoCirculo(p: p, x: e.foto, hoy: e.hoy)
            default: WidgetHoy(p: p, x: e.foto, hoy: e.hoy, plano: modo != .fullColor)
            }
        }
        .widgetURL(p.enlace).modifier(Fondo())
    }
}

struct TodoVista: View {
    @Environment(\.widgetFamily) private var familia
    @Environment(\.widgetRenderingMode) private var modo
    let e: Entrada
    var body: some View {
        Group {
            switch familia {
            case .systemLarge: WidgetResumen(x: e.foto, hoy: e.hoy, plano: modo != .fullColor) { p, v in Link(destination: p.enlace) { v } }
            case .accessoryRectangular: BloqueoResumen(x: e.foto, hoy: e.hoy)
            default: WidgetCuatro(x: e.foto, hoy: e.hoy, plano: modo != .fullColor)
            }
        }
        .widgetURL(URL(string: "zenit://resumen")).modifier(Fondo())
    }
}

private func dato(_ p: Parte, _ d: String) -> some WidgetConfiguration {
    StaticConfiguration(kind: p.rawValue, provider: Proveedor()) { DatoVista(p: p, e: $0) }
        .configurationDisplayName(p.nombre).description(d)
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
}

struct TodoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "todo", provider: Proveedor()) { TodoVista(e: $0) }
            .configurationDisplayName("Todo en uno").description("Recuperación, sueño, esfuerzo y estrés juntos.")
            .supportedFamilies([.systemSmall, .systemLarge, .accessoryRectangular])
    }
}
struct RecuperacionWidget: Widget { var body: some WidgetConfiguration { dato(.recuperacion, "Cómo amaneciste, y tu semana.") } }
struct SuenoWidget: Widget { var body: some WidgetConfiguration { dato(.sueno, "Tu última noche, y tu semana.") } }
struct EsfuerzoWidget: Widget { var body: some WidgetConfiguration { dato(.esfuerzo, "Lo que llevas hoy, y tu semana.") } }
struct EstresWidget: Widget { var body: some WidgetConfiguration { dato(.estres, "La última lectura, y tu semana.") } }
struct EdadWidget: Widget { var body: some WidgetConfiguration { dato(.edad, "Tu edad corporal y qué la mueve.") } }
