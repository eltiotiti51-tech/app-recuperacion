import SwiftUI

struct CoachView: View {
    @EnvironmentObject var e: Estado
    @AppStorage("modelo") private var modelo = Gemini.modeloInicial
    @State private var lista: [Mensaje] = []
    @State private var texto = ""
    @State private var pensando = false
    @State private var falla: String?
    @State private var clave = Llavero.gemini
    @State private var nueva = ""
    @FocusState private var foco: Bool

    private var ideas: [String] {
        ["¿A qué hora me conviene dormir hoy?", e.registro.receso(e.hoy) == nil ? "¿Entreno fuerte o suave hoy?" : "¿Cómo va mi descanso?", "¿Qué me está bajando la recuperación?"]
    }

    var body: some View {
        VStack(spacing: 0) {
            if clave == nil && !e.demo { configurar } else { conversacion }
        }
        .background(Color.fondo.ignoresSafeArea())
        .navigationTitle("Coach")
        .onAppear { clave = Llavero.gemini }
        .task { if e.demo { lista = [Mensaje(mio: true, texto: "¿Entreno fuerte hoy?"), Mensaje(mio: false, texto: "Puedes. Tu recuperación está buena y tu HRV, dentro de lo habitual. Apunta a un esfuerzo de 11 a 14 y no te acuestes tarde.", usado: "recuperación, HRV, meta de esfuerzo")] } }
    }

    private var configurar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Conecta Gemini").font(.title3.bold())
                Text("Pega tu clave de Google AI Studio. Se guarda solo en el llavero de este iPhone.").font(.callout)
                SecureField("Clave de Gemini", text: $nueva).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(.horizontal, 16).frame(height: 48).background(Color.pista, in: Capsule())
                Label("Cada pregunta envía a Google un resumen de tus últimos 14 días: puntajes, HRV, pulso, sueño, entrenamientos, diario y tus notas de Sobre mí, si las dejas encendidas.", systemImage: "paperplane").nota()
                Label("Con una clave del plan gratis, Google puede revisar y usar lo que envías para mejorar sus productos. Con una de pago, no.", systemImage: "exclamationmark.shield").nota()
                Button("Aceptar y guardar") { Llavero.gemini = nueva; clave = Llavero.gemini; nueva = "" }
                    .buttonStyle(BotonAncho(c: .coach)).disabled(nueva.trimmingCharacters(in: .whitespaces).count < 20)
                    .opacity(nueva.trimmingCharacters(in: .whitespaces).count < 20 ? 0.45 : 1)
            }
            .tarjeta().padding(16)
        }
    }

    private var conversacion: some View {
        VStack(spacing: 8) {
            ScrollViewReader { p in
                ScrollView {
                    VStack(spacing: 10) {
                        Text("Gemini responde con tus datos de Salud").font(.subheadline).foregroundColor(.sub).frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(lista) { globo($0).id($0.id) }
                        if pensando { ProgressView().frame(maxWidth: .infinity, alignment: .leading).padding(12) }
                        if let falla { Text(falla).font(.subheadline).foregroundColor(.mal).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4) }
                        Color.clear.frame(height: 1).id("fin")
                    }
                    .padding(.horizontal, 16)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: lista) { _ in withAnimation { p.scrollTo("fin") } }
            }
            if lista.count < 4 && !foco {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(ideas, id: \.self) { q in
                        Button(q) { enviar(q) }.font(.subheadline.weight(.semibold)).foregroundColor(.coach).padding(.horizontal, 16).frame(minHeight: 44).background(Color.tarjeta, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).disabled(pensando)
            }
            HStack(spacing: 6) {
                TextField("Escribe tu pregunta", text: $texto, axis: .vertical).lineLimit(1...4).focused($foco).padding(.leading, 18).padding(.vertical, 12)
                Button { enviar(texto) } label: { Image(systemName: "arrow.up").font(.headline).foregroundColor(.sobre).frame(width: 40, height: 40).background(Color.coach, in: Circle()) }
                    .disabled(pensando || texto.trimmingCharacters(in: .whitespaces).isEmpty).padding(4).accessibilityLabel("Enviar")
            }
            .background(Color.tarjeta, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16).padding(.bottom, 10)
        }
    }

    private func globo(_ m: Mensaje) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(m.texto).textSelection(.enabled)
            if let u = m.usado, !u.isEmpty { Text("Usé: \(u)").nota() }
        }
        .foregroundColor(m.mio ? .sobre : .primary).padding(.horizontal, 15).padding(.vertical, 11)
        .background(m.mio ? Color.coach : .tarjeta, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
        .frame(maxWidth: .infinity, alignment: m.mio ? .trailing : .leading)
        .padding(m.mio ? .leading : .trailing, 44)
    }

    private func enviar(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !pensando, let r = e.resultado, let clave else { return }
        lista.append(Mensaje(mio: true, texto: t))
        texto = ""; falla = nil; pensando = true
        Task {
            defer { pensando = false }
            do { lista.append(try await Gemini.preguntar(lista, contexto: Textos.contexto(r, e.registro, e.sesiones), clave: clave, modelo: modelo)) }
            catch {
                lista.removeLast()
                texto = t
                falla = (error as? URLError) != nil ? "No hay conexión. Tu pregunta quedó escrita para reintentar." : error.localizedDescription
            }
        }
    }
}
