import SwiftUI
import WatchKit

private func vibrar(_ h: WKHapticType) { WKInterfaceDevice.current().play(h) }
private let latido = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

// MARK: Pulso en reposo

struct PulsoView: View {
    @StateObject private var p = Pulsometro()
    @State private var inicio: Date?
    @State private var ahora = Date()
    @State private var listo: Double?
    @State private var falla: String?
    private let dura = 120.0

    var body: some View {
        Group {
            if let v = listo { resultado(v) }
            else if let i = inicio {
                let q = Demo.quedan ?? max(0, dura - ahora.timeIntervalSince(i))
                ZStack {
                    Marcas(f: 1 - q / dura, c: .rosa)
                    Cifra(v: (Demo.pulso ?? p.pulso).map(String.init) ?? "--", d: reloj(q), t: 46)
                }
            } else {
                Antes(icono: "corazon", c: .rosa, texto: "Acostado o sentado, sin hablar. Dura 2 minutos.", error: falla ?? p.error) { p.empezar(); inicio = Date(); vibrar(.start) }
            }
        }
        .navigationTitle("Pulso")
        .onReceive(latido) { t in ahora = t; avanzar() }
        .onDisappear { p.parar() }
        .onAppear { if Demo.fase == "midiendo" { inicio = Date() }; if Demo.fase == "listo" { listo = 58 } }
    }

    private func resultado(_ v: Double) -> some View {
        let x = Contra("pulso", v, unidad: "lpm", mejorBajo: true, margen: 2)
        return VStack(spacing: 8) { Anillo(f: 1, c: .rosa) { Cifra(v: "\(Int(v.rounded()))", d: "lpm") }; Text(x.texto).font(.system(size: z(14), weight: .medium)).foregroundColor(x.c).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
    }

    private func avanzar() {
        guard Demo.fase == nil, let i = inicio, listo == nil else { return }
        if p.error != nil { inicio = nil; return }
        guard ahora.timeIntervalSince(i) >= dura else { return }
        // El primer minuto es para calmarse: cuenta el segundo.
        let v = p.mediana(desde: i.addingTimeInterval(60), hasta: ahora, minimo: 4)
        p.parar()
        inicio = nil
        guard let v else { falla = "El reloj leyó muy poco. Ajústalo a la muñeca y prueba otra vez."; vibrar(.failure); return }
        Historial.guardar("pulso", v)
        listo = v
        let fin = ahora
        Task { vibrar(await Salud.una.guardarMedicion(v, desde: i.addingTimeInterval(60), hasta: fin) ? .success : .failure) }
    }
}

// MARK: Acostado y de pie

struct DePieView: View {
    @StateObject private var p = Pulsometro()
    @State private var inicio: Date?
    @State private var ahora = Date()
    @State private var avisado = false
    @State private var listo: (Double, Double)?
    @State private var falla: String?
    private let mitad = 90.0

    var body: some View {
        Group {
            if let r = listo {
                VStack(spacing: 6) {
                    Anillo(f: min(1, (r.1 - r.0) / 40), c: .rosa, grueso: 11) { Cifra(v: String(format: "%+d", Int((r.1 - r.0).rounded())), d: "al pararte", t: 38) }
                    Par(a: ("Acostado", "\(Int(r.0.rounded()))"), b: ("De pie", "\(Int(r.1.rounded()))"))
                }
            } else if let i = inicio {
                let s = Demo.fase == nil ? ahora.timeIntervalSince(i) : 120, parado = s >= mitad
                VStack(spacing: 4) {
                    Anillo(f: s / (2 * mitad), c: .rosa) { Cifra(v: (Demo.pulso ?? p.pulso).map(String.init) ?? "--", d: reloj((parado ? 2 : 1) * mitad - s), t: 38) }
                    Text(parado ? "Quédate de pie" : "Quédate acostado").font(.system(size: z(16), weight: .semibold))
                }
            } else {
                Antes(icono: "pie", c: .rosa, texto: "Acuéstate. Cuando vibre, párate y quédate quieto. Son 3 minutos. Si te mareas, siéntate.", error: falla ?? p.error) { p.empezar(); avisado = false; inicio = Date(); vibrar(.start) }
            }
        }
        .navigationTitle("De pie")
        .onReceive(latido) { t in ahora = t; avanzar() }
        .onDisappear { p.parar() }
        .onAppear { if Demo.fase == "midiendo" { inicio = Date() }; if Demo.fase == "listo" { listo = (56, 74) } }
    }

    private func avanzar() {
        guard Demo.fase == nil, let i = inicio, listo == nil else { return }
        if p.error != nil { inicio = nil; return }
        let s = ahora.timeIntervalSince(i)
        if s >= mitad, !avisado { avisado = true; vibrar(.notification) }
        guard s >= 2 * mitad else { return }
        // Cuentan los últimos 40 segundos de cada parte.
        let a = p.mediana(desde: i.addingTimeInterval(mitad - 40), hasta: i.addingTimeInterval(mitad), minimo: 3)
        let b = p.mediana(desde: i.addingTimeInterval(2 * mitad - 40), hasta: ahora, minimo: 3)
        p.parar()
        inicio = nil
        guard let a, let b else { falla = "El reloj leyó muy poco. Ajústalo a la muñeca y prueba otra vez."; vibrar(.failure); return }
        Historial.guardar("depie", b - a)
        listo = (a, b)
        vibrar(.success)
    }
}

// MARK: Reflejos

struct ReflejosView: View {
    private enum Fase { case antes, espera, toca, muestra, listo }
    @State private var fase = Fase.antes
    @State private var inicio = Date()
    @State private var aparecio = 0.0
    @State private var tiempos: [Double] = []
    @State private var adelantos = 0
    @State private var ultimo = 0
    @State private var turno = 0
    private let dura = 180.0
    /// Más que esto es una distracción.
    private let corte = 500.0

    var body: some View {
        Group {
            switch fase {
            case .antes:
                Antes(icono: "rayo", c: .rosa, texto: "Toca apenas la pantalla se ponga rosada. Dura 3 minutos.", error: nil) { partir() }
            case .listo: resultado
            default:
                ZStack {
                    Circle().fill(fase == .toca ? Color.rosa : Color.tarjeta)
                    switch fase {
                    case .toca: Text("¡Toca!").font(.system(size: z(34), weight: .bold)).foregroundColor(.black)
                    case .muestra: Cifra(v: ultimo > 0 ? "\(ultimo)" : "Antes", d: ultimo > 0 ? "ms" : "de tiempo", t: 34)
                    default: Text("Espera").font(.system(size: z(17))).foregroundColor(.gris)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                // Al bajar el dedo, no al soltarlo.
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in toco() }.onEnded { _ in abajo = false })
            }
        }
        .navigationTitle("Reflejos")
        .onDisappear { turno += 1 }
        .onAppear {
            if Demo.fase == "midiendo" { fase = .toca }
            if Demo.fase == "listo" { tiempos = [270, 284, 290, 540]; fase = .listo }
        }
    }

    @State private var abajo = false

    @ViewBuilder private var resultado: some View {
        let v = Historial.mediana(tiempos), n = tiempos.filter { $0 > corte }.count, x = Contra("reflejos", v, unidad: "ms", mejorBajo: true, margen: 12)
        VStack(spacing: 5) {
            Anillo(f: (600 - v) / 450, c: .rosa) { Cifra(v: "\(Int(v.rounded()))", d: "ms", t: 40) }
            Text(x.texto).font(.system(size: z(14), weight: .medium)).foregroundColor(x.c).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(n == 1 ? "1 distracción" : "\(n) distracciones").font(.system(size: z(13))).foregroundColor(.gris)
        }
    }

    private func partir() {
        (tiempos, adelantos, inicio) = ([], 0, Date())
        esperar()
    }

    private func esperar() {
        guard Date().timeIntervalSince(inicio) < dura else { terminar(); return }
        fase = .espera
        turno += 1
        let mio = turno
        DispatchQueue.main.asyncAfter(deadline: .now() + .random(in: 1...4)) {
            guard mio == turno, fase == .espera else { return }
            fase = .toca
            aparecio = ProcessInfo.processInfo.systemUptime
            // Si no toca en 3 segundos, cuenta como distracción y sigue.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                guard mio == turno, fase == .toca else { return }
                anotar(3000)
            }
        }
    }

    private func toco() {
        guard !abajo else { return }
        abajo = true
        if fase == .toca {
            let ms = (ProcessInfo.processInfo.systemUptime - aparecio) * 1000
            // Menos de 100 ms no es reacción: fue suerte.
            if ms < 100 { adelantos += 1; mostrar(0) } else { anotar(ms) }
        } else if fase == .espera { adelantos += 1; mostrar(0) }
    }

    private func anotar(_ ms: Double) {
        tiempos.append(ms)
        mostrar(Int(ms.rounded()))
    }

    private func mostrar(_ n: Int) {
        ultimo = n
        fase = .muestra
        turno += 1
        let mio = turno
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { if mio == turno { esperar() } }
    }

    private func terminar() {
        guard tiempos.count >= 10 else { fase = .antes; return }
        fase = .listo
        Historial.guardar("reflejos", Historial.mediana(tiempos))
        vibrar(.success)
    }
}

// MARK: Bajada del pulso

struct BajadaView: View {
    @StateObject private var p = Pulsometro()
    @State private var inicio: Date?
    @State private var ahora = Date()
    @State private var primero: Double?
    @State private var listo: (Double, Double)?
    @State private var falla: String?

    var body: some View {
        Group {
            if let r = listo {
                VStack(spacing: 6) {
                    Anillo(f: min(1, (r.0 - r.1) / 60), c: .verde, grueso: 11) { Cifra(v: "−\(Int((r.0 - r.1).rounded()))", d: "en 1 minuto", t: 38) }
                    Par(a: ("Al parar", "\(Int(r.0.rounded()))"), b: ("Después", "\(Int(r.1.rounded()))"))
                }
            } else if let i = inicio {
                let s = Demo.fase == nil ? ahora.timeIntervalSince(i) : 25
                VStack(spacing: 4) {
                    Anillo(f: s / 60, c: .verde) { Cifra(v: (Demo.pulso ?? p.pulso).map(String.init) ?? "--", d: reloj(60 - s), t: 38) }
                    Text("Quédate quieto").font(.system(size: z(16), weight: .semibold))
                }
            } else {
                Antes(icono: "baja", c: .verde, texto: "Termina tu entrenamiento en el reloj y toca Empezar al tiro. Dura 1 minuto.", error: falla ?? p.error) { partir() }
            }
        }
        .navigationTitle("Bajada")
        .onReceive(latido) { t in ahora = t; avanzar() }
        .onDisappear { p.parar() }
        .onAppear { if Demo.fase == "midiendo" { inicio = Date() }; if Demo.fase == "listo" { listo = (164, 131) } }
    }

    private func partir() {
        (primero, falla, inicio) = (nil, nil, Date())
        vibrar(.start)
        Task {
            // El sensor demora en partir: el pulso al parar sale de lo que midió el entrenamiento.
            primero = await Salud.una.ultimoPulso(segundos: 45)
            p.empezar()
        }
    }

    private func avanzar() {
        guard Demo.fase == nil, let i = inicio, listo == nil else { return }
        if p.error != nil { inicio = nil; return }
        guard ahora.timeIntervalSince(i) >= 60 else { return }
        let b = p.mediana(desde: i.addingTimeInterval(48), hasta: ahora.addingTimeInterval(1), minimo: 1)
        let a = primero
        p.parar()
        inicio = nil
        guard let a else { falla = "No encontré tu pulso al parar. Úsala justo después de entrenar con el reloj."; vibrar(.failure); return }
        guard let b else { falla = "El reloj leyó muy poco. Ajústalo a la muñeca."; vibrar(.failure); return }
        Historial.guardar("bajada", a - b)
        listo = (a, b)
        vibrar(.success)
    }
}

// MARK: Respiración guiada

struct RespirarView: View {
    @StateObject private var p = Pulsometro()
    @State private var inicio: Date?
    @State private var ahora = Date()
    @State private var paso = -1
    @State private var listo: (Int, Int)?
    private let dura = 120.0, ciclo = 5.0

    var body: some View {
        Group {
            if let r = listo {
                VStack(spacing: 8) {
                    Anillo(f: 1, c: .morado) { Cifra(v: "\(r.1)", d: "lpm") }
                    Text(r.1 < r.0 ? "\(r.0 - r.1) menos que al partir" : "Igual que al partir").font(.system(size: z(13), weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundColor(r.1 < r.0 ? .verde : .gris)
                }
            } else if inicio != nil {
                let dentro = paso % 2 == 0
                VStack(spacing: 2) {
                    ZStack {
                        ForEach([1.0, 0.76, 0.52], id: \.self) { k in Circle().fill(Color.morado.opacity(k == 1 ? 0.16 : k > 0.6 ? 0.3 : 0.65)).scaleEffect(k * (dentro ? 1 : 0.62)) }
                        Text(dentro ? "Inhala" : "Exhala").font(.system(size: z(19), weight: .semibold))
                    }
                    .animation(Demo.fase == nil ? .easeInOut(duration: ciclo) : nil, value: dentro)
                    HStack(spacing: 5) {
                        Icono(n: "corazon", lado: 15).foregroundColor(.rosa)
                        Text((Demo.pulso ?? p.pulso).map(String.init) ?? "--").font(.system(size: z(18), weight: .semibold)).monospacedDigit()
                        Spacer()
                        Text(reloj(Demo.quedan ?? dura - ahora.timeIntervalSince(inicio!))).font(.system(size: z(15))).foregroundColor(.gris).monospacedDigit()
                    }
                    .padding(.horizontal, 6)
                }
            } else {
                Antes(icono: "flor", c: .morado, texto: "Inhala cuando crece y exhala cuando se achica. Son 2 minutos.", error: p.error) { p.empezar(); paso = 0; inicio = Date(); vibrar(.start) }
            }
        }
        .navigationTitle("Respirar")
        .onReceive(latido) { t in ahora = t; avanzar() }
        .onDisappear { p.parar() }
        .onAppear { if Demo.fase == "midiendo" { inicio = Date(); paso = 0 }; if Demo.fase == "listo" { listo = (65, 61) } }
    }

    private func avanzar() {
        guard Demo.fase == nil, let i = inicio, listo == nil else { return }
        let s = ahora.timeIntervalSince(i), k = Int(s / ciclo)
        if s >= dura || p.error != nil {
            let a = p.lecturas.prefix(3).map(\.v), b = p.lecturas.suffix(3).map(\.v)
            p.parar()
            inicio = nil
            if p.lecturas.count >= 6 { listo = (Int(Historial.mediana(a).rounded()), Int(Historial.mediana(b).rounded())) }
            vibrar(.success)
        } else if k != paso { paso = k; vibrar(k % 2 == 0 ? .directionUp : .directionDown) }
    }
}
