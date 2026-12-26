import SwiftUI
import UIKit

/// Manda a Domo lo que arma `EnvioDomo`. Sin dirección o sin clave no hace nada.
@MainActor
enum Domo {
    nonisolated static let claveDireccion = "domo-direccion"
    nonisolated static let claveEstado = "domo-estado"

    private static var ultimo: EnvioDomo?
    private static var cuando = Date.distantPast
    private static var espera: Task<Void, Never>?
    private static var fondo = UIBackgroundTaskIdentifier.invalid

    nonisolated static var conectado: Bool { direccion != nil && Llavero.domo != nil }

    nonisolated private static var direccion: URL? {
        UserDefaults.standard.string(forKey: claveDireccion).flatMap { URL(string: "https://\($0)/api/domo/zenit") }
    }

    /// De lo que se pegue queda solo el sitio: siempre se usa https.
    nonisolated static func sitio(_ s: String) -> String? {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let c = URLComponents(string: t.contains("://") ? t : "https://" + t), let h = c.host, h.contains(".") else { return nil }
        return h.lowercased()
    }

    static func desconectar() {
        espera?.cancel()
        soltar()
        Llavero.domo = nil
        UserDefaults.standard.removeObject(forKey: claveDireccion)
        UserDefaults.standard.removeObject(forKey: claveEstado)
        ultimo = nil
    }

    /// Tras anotar en el diario: espera al último toque y termina aunque se cierre la app.
    static func pronto(_ r: Resultado?, _ reg: Registro, hoy: Dia) {
        guard conectado, let r else { return }
        espera?.cancel()
        if fondo == .invalid { fondo = UIApplication.shared.beginBackgroundTask { soltar() } }
        espera = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            await enviar(r, reg, hoy: hoy)
            // Si entretanto hubo otro toque, el tiempo extra lo suelta ese envío.
            if !Task.isCancelled { soltar() }
        }
    }

    private static func soltar() {
        guard fondo != .invalid else { return }
        UIApplication.shared.endBackgroundTask(fondo)
        fondo = .invalid
    }

    /// Lo mismo no se repite antes de una hora.
    static func enviar(_ r: Resultado, _ reg: Registro, hoy: Dia, forzar: Bool = false) async {
        guard let u = direccion, let clave = Llavero.domo else { return }
        let e = EnvioDomo(r, reg, hoy: hoy)
        guard forzar || e != ultimo || Date().timeIntervalSince(cuando) > 3600 else { return }
        var q = URLRequest(url: u, timeoutInterval: 20)
        q.httpMethod = "POST"
        q.setValue("application/json", forHTTPHeaderField: "Content-Type")
        q.setValue(clave, forHTTPHeaderField: "x-zenit-clave")
        q.httpBody = try? JSONEncoder().encode(e)
        let texto: String
        do {
            let (_, resp) = try await URLSession.shared.data(for: q, delegate: SinDesvios())
            switch (resp as? HTTPURLResponse)?.statusCode ?? 0 {
            case 200:
                (ultimo, cuando) = (e, Date())
                texto = "Enviado el \(F.corto(Cal.dia(cuando.timeIntervalSince1970))), \(F.hora(cuando.timeIntervalSince1970))"
            case 401: texto = "Domo no aceptó la clave."
            case 404: texto = "Domo no está en esa dirección."
            case let n: texto = "Domo respondió con un error (\(n)). Se reintenta solo."
            }
        } catch {
            if Task.isCancelled { return }
            texto = "Sin conexión con Domo. Se reintenta solo."
        }
        UserDefaults.standard.set(texto, forKey: claveEstado)
    }
}

/// La clave no viaja a otro sitio si la dirección redirige.
private final class SinDesvios: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct DomoSeccion: View {
    @EnvironmentObject var e: Estado
    @AppStorage(Domo.claveEstado) private var estado = ""
    @State private var conectado = Domo.conectado
    @State private var direccion = ""
    @State private var clave = ""
    @State private var enviando = false

    var body: some View {
        Section {
            if conectado {
                Text(estado.isEmpty ? "Todavía no se envía nada." : estado)
                Button(enviando ? "Enviando…" : "Enviar ahora") { enviar() }.disabled(enviando)
                Button("Desconectar Domo", role: .destructive) { Domo.desconectar(); conectado = false }
            } else {
                TextField("Dirección", text: $direccion).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Clave", text: $clave)
                Button("Conectar") {
                    guard let s = Domo.sitio(direccion) else { return }
                    UserDefaults.standard.set(s, forKey: Domo.claveDireccion)
                    Llavero.domo = clave
                    (direccion, clave, conectado) = ("", "", Domo.conectado)
                    enviar()
                }
                .disabled(Domo.sitio(direccion) == nil || clave.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        } header: { Text("Domo") } footer: {
            Text("Envía a tu Domo cuánto dormiste, cuánto necesitas dormir, a qué hora sueles despertar, si entrenaste o estás en receso y tu diario de los últimos \(EnvioDomo.ventana) días. No envía pulso, HRV, recuperación, estrés ni notas.")
        }
    }

    private func enviar() {
        guard !e.demo, let r = e.resultado else { return }
        enviando = true
        Task { await Domo.enviar(r, e.registro, hoy: e.hoy, forzar: true); enviando = false }
    }
}
