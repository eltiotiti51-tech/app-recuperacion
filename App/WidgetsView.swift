import SwiftUI

/// Muestra los widgets con los datos de hoy y cómo ponerlos.
struct WidgetsView: View {
    @EnvironmentObject var e: Estado
    var body: some View {
        Pantalla(t: "Widgets", sub: "Así se ven con tus datos") {
            VStack(alignment: .leading, spacing: 7) {
                Text("Cómo ponerlos").font(.headline)
                Text("1. Mantén presionado un espacio vacío de tu pantalla de inicio.\n2. Toca Editar y luego Agregar widget.\n3. Busca Zenit, desliza para elegir el tamaño y toca Agregar.").font(.subheadline).foregroundColor(.sub)
                if Buzon.carpeta == nil && !e.demo { Label("Esta instalación no incluye los widgets. Instálala de nuevo y elige conservar las extensiones.", systemImage: "exclamationmark.triangle").nota() }
            }
            .tarjeta()
            if let r = e.resultado {
                let x = foto(r)
                Titulo("Hoy")
                par { WidgetCuatro(x: x, hoy: e.hoy) } _: { WidgetHoy(p: .recuperacion, x: x, hoy: e.hoy) }
                par { WidgetHoy(p: .sueno, x: x, hoy: e.hoy) } _: { WidgetHoy(p: .esfuerzo, x: x, hoy: e.hoy) }
                par { WidgetHoy(p: .estres, x: x, hoy: e.hoy) } _: { WidgetHoy(p: .edad, x: x, hoy: e.hoy) }
                Titulo("Semana")
                ForEach(Parte.allCases) { p in marco(ancho: 338, alto: 158) { WidgetSemana(p: p, x: x, hoy: e.hoy) } }
                Titulo("Todo en uno")
                marco(ancho: 338, alto: 354) { WidgetResumen(x: x, hoy: e.hoy) { _, v in v } }
                Titulo("Pantalla de bloqueo")
                HStack(spacing: 10) {
                    BloqueoCirculo(p: .recuperacion, x: x, hoy: e.hoy).frame(width: 62, height: 62)
                    BloqueoCirculo(p: .estres, x: x, hoy: e.hoy).frame(width: 62, height: 62)
                    BloqueoResumen(x: x, hoy: e.hoy).frame(width: 150, height: 62)
                }
                .padding(18).frame(maxWidth: .infinity).background(LinearGradient(colors: [Color(claro: 0x0C3B39, oscuro: 0x0C3B39), Color(claro: 0x3B1F63, oscuro: 0x3B1F63)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .environment(\.colorScheme, .dark)
            }
        }
    }

    private func foto(_ r: Resultado) -> Foto {
        var x = Foto(resultado: r)
        for p in Parte.allCases { x.vistas[p.rawValue] = UserDefaults.standard.string(forKey: p.clave) }
        x.inicioReceso = e.registro.receso(e.hoy)?.desde
        return x
    }

    private func par<A: View, B: View>(@ViewBuilder _ a: () -> A, @ViewBuilder _ b: () -> B) -> some View {
        HStack(spacing: 14) { marco(ancho: 158, alto: 158, a); marco(ancho: 158, alto: 158, b) }.frame(maxWidth: .infinity)
    }

    private func marco<A: View>(ancho: CGFloat, alto: CGFloat, @ViewBuilder _ v: () -> A) -> some View {
        v().padding(16).frame(width: ancho, height: alto).background(Color.tarjeta, in: RoundedRectangle(cornerRadius: 24, style: .continuous)).frame(maxWidth: ancho > 200 ? .infinity : nil)
    }
}
