import SwiftUI

// MARK: Elegir

/// Menú que aparece al mantener presionada una tarjeta.
struct MenuVista: View {
    let p: Parte
    @Binding var v: Vista
    var body: some View {
        Picker(p.nombre, selection: $v) {
            ForEach(Vista.allCases, id: \.self) { x in
                Label(p.nombre(x), systemImage: x == .linea ? (p == .estres ? "chart.bar.fill" : "ruler") : (p == .estres ? "gauge.medium" : "circle.dashed")).tag(x)
            }
        }
    }
}

struct VistasView: View {
    @AppStorage("vistaRecuperacion") private var recuperacion = Parte.recuperacion.inicial
    @AppStorage("vistaSueno") private var sueno = Parte.sueno.inicial
    @AppStorage("vistaEsfuerzo") private var esfuerzo = Parte.esfuerzo.inicial
    @AppStorage("vistaEstres") private var estres = Parte.estres.inicial
    @AppStorage("vistaEdad") private var edad = Parte.edad.inicial

    var body: some View {
        Form {
            Section {
                ForEach(Parte.allCases) { p in fila(p, valor(p)) }
            } footer: { Text("También puedes mantener presionada una tarjeta del Resumen para cambiarla.") }
            Section {
                Button("Ver todo en círculo") { for p in Parte.allCases { valor(p).wrappedValue = .circulo } }
                Button("Volver al diseño original") { for p in Parte.allCases { valor(p).wrappedValue = p.inicial } }
            }
        }
        .navigationTitle("Cómo se ven tus datos").navigationBarTitleDisplayMode(.inline)
    }

    private func valor(_ p: Parte) -> Binding<Vista> {
        switch p {
        case .recuperacion: return $recuperacion
        case .sueno: return $sueno
        case .esfuerzo: return $esfuerzo
        case .estres: return $estres
        case .edad: return $edad
        }
    }

    private func fila(_ p: Parte, _ v: Binding<Vista>) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(p.nombre).font(.callout.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 22)
            ForEach(Vista.allCases, id: \.self) { x in
                let si = v.wrappedValue == x
                Button { v.wrappedValue = x } label: {
                    VStack(spacing: 6) {
                        Miniatura(p: p, v: x).frame(width: 88, height: 62)
                            .background(Color.fondo, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(si ? Color.coach : Color.linea, lineWidth: si ? 2.5 : 1))
                        Text(p.nombre(x)).font(.footnote).lineLimit(1).minimumScaleFactor(0.8)
                        Image(systemName: si ? "checkmark.circle.fill" : "circle").font(.title3).foregroundColor(si ? .coach : .sub)
                    }
                    .frame(width: 88).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore).accessibilityLabel("\(p.nombre), \(p.nombre(x))").accessibilityAddTraits(si ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.vertical, 6)
    }
}

/// Dibujo chico de cada forma, para elegir mirando.
struct Miniatura: View {
    let p: Parte
    let v: Vista
    var body: some View {
        if v == .circulo {
            if p == .estres {
                Aro(0.45, lado: 52, colorMarca: .primary, giro: 230, tenue: 0.45, sigue: true, color: { Color.logo($0) }) { EmptyView() }
            } else {
                Aro(p == .esfuerzo ? 0.55 : p == .edad ? 0.4 : 0.76, lado: 50, marca: p == .edad ? 0.6 : p == .esfuerzo ? nil : 0.6, colorMarca: p == .edad ? .primary : .coach, giro: p == .edad ? 250 : 360, color: { _ in p.color }) { EmptyView() }
            }
        } else {
            switch p {
            case .recuperacion, .esfuerzo:
                Regla(pos: p == .esfuerzo ? 55 : 76, c: p.color, bajo: 50, alto: 88, marcas: 17, h: 24).padding(.horizontal, 12)
            case .sueno:
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.pista)
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(p.color).frame(width: 48)
                }
                .frame(width: 64, height: 20)
            case .estres:
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(Array([12, 18, 9, 26, 34, 22, 14].enumerated()), id: \.offset) { _, h in Capsule().fill(p.color).frame(width: 5, height: CGFloat(h)) }
                }
            case .edad:
                Capsule().fill(Color.pista).frame(height: 7).overlay(Circle().fill(p.color).frame(width: 15, height: 15).offset(x: -8)).padding(.horizontal, 12)
            }
        }
    }
}
