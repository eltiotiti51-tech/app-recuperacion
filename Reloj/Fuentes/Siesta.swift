import Foundation
import WatchKit

/// La siesta usa la alarma de Apple: el reloj vibra aunque la app esté cerrada. Solo se puede programar una a la vez.
@MainActor
final class Siesta: NSObject, ObservableObject {
    static let una = Siesta()
    @Published var hasta: Date? = UserDefaults.standard.object(forKey: "siesta") as? Date
    @Published var minutos = UserDefaults.standard.object(forKey: "siestaMinutos") as? Int ?? 20
    @Published var sonando = false
    @Published var error: String?
    private var sesion: WKExtendedRuntimeSession?

    var activa: Bool { hasta.map { $0 > Date() } ?? false || sonando }

    func empezar() {
        parar()
        let fin = Date().addingTimeInterval(Double(minutos) * 60), s = WKExtendedRuntimeSession()
        s.delegate = self
        s.start(at: fin)
        (sesion, hasta, error) = (s, fin, nil)
        UserDefaults.standard.set(fin, forKey: "siesta")
        UserDefaults.standard.set(minutos, forKey: "siestaMinutos")
        WKInterfaceDevice.current().play(.start)
    }

    func parar() {
        sesion?.invalidate()
        (sesion, hasta, sonando) = (nil, nil, false)
        UserDefaults.standard.removeObject(forKey: "siesta")
    }

    /// Si el reloj cerró la app mientras tanto, la devuelve con la alarma en curso.
    func retomar(_ s: WKExtendedRuntimeSession) {
        s.delegate = self
        sesion = s
        if s.state == .running { sonar(s) }
    }

    private func sonar(_ s: WKExtendedRuntimeSession) {
        sonando = true
        s.notifyUser(hapticType: .notification) { _ in 2 }
    }
}

extension Siesta: WKExtendedRuntimeSessionDelegate {
    nonisolated func extendedRuntimeSessionDidStart(_ s: WKExtendedRuntimeSession) { Task { @MainActor in self.sonar(s) } }
    nonisolated func extendedRuntimeSessionWillExpire(_ s: WKExtendedRuntimeSession) {}
    nonisolated func extendedRuntimeSession(_ s: WKExtendedRuntimeSession, didInvalidateWith r: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        let falla = error != nil
        Task { @MainActor in
            guard self.sesion === s else { return }
            if falla, !self.sonando { self.error = "El reloj no aceptó la alarma. Prueba otra vez." }
            self.parar()
        }
    }
}

final class Delegado: NSObject, WKApplicationDelegate {
    func handle(_ s: WKExtendedRuntimeSession) { Task { @MainActor in Siesta.una.retomar(s) } }
    func handleActiveWorkoutRecovery() { Task { @MainActor in Pesas.una.retomar() } }
}
