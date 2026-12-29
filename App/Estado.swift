import BackgroundTasks
import SwiftUI
import WidgetKit

@MainActor
final class Estado: ObservableObject {
    @Published private(set) var resultado: Resultado?
    @Published private(set) var sesiones: [Sesion] = []
    @Published var registro: Registro {
        didSet {
            guard !demo else { return }
            Archivo.guardar(registro, "registro.json")
            if registro.habitos != oldValue.habitos || registro.apagados != oldValue.apagados || registro.recesos != oldValue.recesos || registro.metas != oldValue.metas {
                Domo.pronto(resultado, registro, hoy: hoy)
            }
        }
    }
    @Published private(set) var cargando = false
    @Published var aviso: Aviso?
    @Published var reemplazo: Reemplazo?
    /// Pantalla que pidió abrir un widget.
    @Published var ir: String?
    @AppStorage("conectado") var conectado = false

    struct Aviso: Identifiable { let id = UUID(); var titulo: String; var texto: String }
    /// Un CSV con menos sesiones que el actual: se pregunta antes de reemplazar.
    struct Reemplazo: Identifiable { let id = UUID(); var datos: Data; var nuevas: Int; var actuales: Int }

    let demo = ProcessInfo.processInfo.arguments.contains("-demo")
    private let salud = Salud()
    private(set) var datos: Datos?
    private var ultima = Date.distantPast
    /// Días anteriores a los de `resultado`, solo para mirar el esfuerzo hacia atrás.
    @Published private(set) var antiguos: [DiaCarga] = []
    @Published private(set) var leyendoAntiguos = false
    private var claveAntiguos = ""
    @Published private(set) var pasados: [ResumenDia] = []
    @Published private(set) var leyendoPasados = false
    private var pasadosDe: Dia?
    private var tarea: Task<Void, Never>?

    init() {
        registro = Archivo.leer(Registro.self, "registro.json") ?? Registro()
        if demo {
            var c = DateComponents(); (c.year, c.month, c.day, c.hour, c.minute) = (2026, 12, 24, 21, 40)
            let ahora = Cal.c.date(from: c)!.timeIntervalSince1970
            let (d, r, s) = Demo.crear(ahora)
            (datos, registro, sesiones, conectado) = (d, r, s, true)
            if ProcessInfo.processInfo.arguments.contains("-receso") {
                registro.recesos = [Receso(desde: Cal.sumar(20261224, -11), hasta: nil, motivo: "lesión")]
                registro.notas = [Nota(dia: 20261220, texto: "Trabajo de noche los jueves"), Nota(dia: 20261222, texto: "Quiero correr 10 km en marzo")]
            }
            if ProcessInfo.processInfo.arguments.contains("-signos") {
                var x = d
                let a = Cal.inicio(20261224) + 3600, b = a + 9 * 3600
                x.pulso = x.pulso.map { m in
                    guard m.t > a, m.t < b else { return m }
                    let k = m.t - a
                    return Muestra(t: m.t, v: m.v + 9 + ((9000...9700).contains(k) || (20000...20400).contains(k) ? 14 : 0))
                }
                for i in x.hrv.indices where x.hrv[i].t > a && x.hrv[i].t < b { x.hrv[i].rmssd = 19; x.hrv[i].sdnn = 19 }
                x.hrv.append(LecturaHRV(t: a + 14000, sdnn: 19, rmssd: 19))
                x.ordenar()
                datos = x
            }
            // Suficientes noches anotadas para ver el impacto por tragos.
            if ProcessInfo.processInfo.arguments.contains("-tragos") {
                let q = Motor(datos: datos ?? d, registro: registro, sesiones: sesiones, ahora: ahora).calcular().dias.suffix(88).filter { $0.recuperacion != nil }.sorted { $0.recuperacion! < $1.recuperacion! }
                for (i, x) in q.enumerated() { registro.habitos[Cal.sumar(x.dia, -1), default: Habitos()].anotar(tragos: i < 6 ? 6 : i < 13 ? 3 : (20..<28).contains(i) ? 1 : 0) }
            }
            if ProcessInfo.processInfo.arguments.contains("-cafe") {
                registro.habitos[20261224, default: Habitos()].cafeina = 3
                registro.habitos[20261224]?.ultimaTaza = 930
                registro.habitos[20261224]?.anotar(tragos: 2)
            }
            // Reloj recién puesto: pocas noches con qué comparar.
            if ProcessInfo.processInfo.arguments.contains("-nuevo") {
                var x = datos ?? d
                x.pulso = x.pulso.filter { $0.t > Cal.inicio(20261222) - 6 * 3600 }
                x.reposo = []
                datos = x
            }
            if ProcessInfo.processInfo.arguments.contains("-recorrer") { registro.despertares = [20261224: [Despertar(t: Cal.inicio(20261224) + 12720, respuesta: .si, minutos: 15)]] }
            if ProcessInfo.processInfo.arguments.contains("-corta") { registro.horarios[20261224] = Horario(a: Cal.inicio(20261224) + 7260, b: Cal.inicio(20261224) + 29460) }
            resultado = Motor(datos: datos ?? d, registro: registro, sesiones: s, ahora: ahora).calcular()
            return
        }
        resultado = Archivo.leer(Resultado.self, "resultado.json")
        if let d = try? Data(contentsOf: Archivo.hevy) { sesiones = (try? Hevy.leer(d)) ?? [] }
    }

    var hoy: Dia { demo ? 20261224 : Cal.dia(Date().timeIntervalSince1970) }
    var dia: ResumenDia? { resultado?.hoy.flatMap { $0.dia == hoy ? $0 : nil } }
    var dudas: [DudaMancuerna] { Hevy.dudas(sesiones, registro) }

    var estadoDatos: [DatoEstado] { resultado.map { DatoEstado.lista($0, registro, datos, sesiones, hoy: hoy, ahora: demo ? $0.calculado : Date().timeIntervalSince1970) } ?? [] }

    // MARK: Salud

    func conectar() async {
        do {
            try await salud.pedirPermiso()
            conectado = true
            if registro.nacimiento == nil, let n = salud.nacimiento { registro.nacimiento = n }
            await actualizar(forzar: true)
        } catch {
            aviso = Aviso(titulo: "No se pudo conectar con Salud", texto: error.localizedDescription + Estado.pistaFirma)
        }
    }

    private static var pistaFirma: String {
        Firma.leer().estado == .sinSalud ? "\n\nEsta instalación no trae el permiso de Salud. Instálala con iloader-Salud." : ""
    }

    func actualizar(forzar: Bool = false) async {
        guard conectado, !demo, !cargando, forzar || Date().timeIntervalSince(ultima) > 60 else { return }
        cargando = true
        defer { cargando = false }
        if UIApplication.shared.applicationState == .active, await salud.faltaPreguntar() { try? await salud.pedirPermiso() }
        do {
            let nuevos = try await salud.leer()
            datos = nuevos
            var reg = registro
            if reg.sumarReloj(tragos: nuevos.tragos, cafeina: nuevos.cafeina, desde: Cal.sumar(hoy, 1 - Salud.diasReloj)) { registro = reg }
            ultima = Date()
            if registro.nacimiento == nil, let n = salud.nacimiento { registro.nacimiento = n }
            await calcular()
        } catch {
            // Con el teléfono bloqueado Salud no responde: se queda lo último calculado.
            if resultado == nil { aviso = Aviso(titulo: "No se pudo leer Salud", texto: error.localizedDescription) }
        }
    }

    private func calcular() async {
        guard let datos else { return }
        let m = Motor(datos: datos, registro: registro, sesiones: sesiones, ahora: demo ? resultado!.calculado : Date().timeIntervalSince1970)
        let r = await Task.detached(priority: .userInitiated) { m.calcular() }.value
        resultado = r
        if !demo {
            Archivo.guardar(r, "resultado.json")
            publicar()
            await Avisos.programar(r, registro)
            if let d = r.hoy, d.dia == hoy { await salud.dejarParaReloj(d, dormir: r.dormirCerca.map { F.horaNoche($0) }) }
            // Con la app abierta no se espera la red; en segundo plano sí, o el iPhone la corta antes.
            let envio = Task { await Domo.enviar(r, registro, hoy: hoy) }
            if UIApplication.shared.applicationState == .background { await envio.value }
        }
    }

    /// Deja lo último a los widgets.
    func publicar() {
        guard !demo, let r = resultado else { return }
        if Buzon.guardar(r, registro) { WidgetCenter.shared.reloadAllTimelines() }
    }

    // MARK: Historial

    var cargas: [DiaCarga] {
        guard let r = resultado else { return antiguos }
        let desde = r.dias.first?.dia ?? hoy
        return antiguos.filter { $0.dia < desde } + r.dias.map { DiaCarga(dia: $0.dia, esfuerzo: $0.esfuerzo, actividades: $0.actividades) }
    }

    /// Se lee al abrir Esfuerzo y se repite solo si cambió el día, Hevy o el pulso máximo.
    func cargarAntiguos() async {
        guard !demo, !leyendoAntiguos, let r = resultado, let primero = r.dias.first?.dia else { return }
        let clave = "\(hoy)-\(sesiones.count)-\(Int(r.pulsoMaximo))-\(registro.mancuernas.count)"
        guard clave != claveAntiguos else { return }
        leyendoAntiguos = true
        defer { leyendoAntiguos = false }
        guard let d = try? await salud.leerAntiguo() else { return }
        let m = Motor(datos: d, registro: registro, sesiones: sesiones, ahora: Date().timeIntervalSince1970), maximo = r.pulsoMaximo
        let desde = Cal.sumar(hoy, -730), hasta = Cal.sumar(primero, -1)
        antiguos = await Task.detached(priority: .userInitiated) { m.cargas(desde, hasta, maximo: maximo) }.value
        claveAntiguos = clave
    }

    func pulso(de a: Actividad) async -> [Muestra] {
        if let q = datos?.pulso, let p = q.first, p.t <= a.a { return Array(q.corte(a.a, a.b) { $0.t }) }
        return demo ? [] : ((try? await salud.pulso(a.a, a.b)) ?? [])
    }

    /// Más de un año de días completos, para los meses que ya no están en `resultado`.
    var dias: [ResumenDia] {
        guard let r = resultado else { return [] }
        let desde = r.dias.first?.dia ?? hoy
        return pasados.filter { $0.dia < desde } + r.dias
    }

    /// Es una lectura larga: se pide solo al mirar meses antiguos, una vez al día.
    func cargarPasados() async {
        guard !demo, !leyendoPasados, pasadosDe != hoy, let primero = resultado?.dias.first?.dia else { return }
        leyendoPasados = true
        defer { leyendoPasados = false }
        guard let d = try? await salud.leer(dias: 560) else { return }
        let reg = registro, ses = sesiones
        pasados = await Task.detached(priority: .userInitiated) {
            Motor.pasados(d, reg, ses, antesDe: primero, pasadas: 3)
        }.value
        pasadosDe = hoy
    }

    // MARK: Segundo plano

    /// SideStore cambia el identificador de la app y también este.
    static let tareaFondo = (Bundle.main.bundleIdentifier ?? "") + ".actualizar"

    /// El iPhone decide cuándo; suele ser más seguido si la app se abre a diario.
    static func pedirFondo() {
        let t = BGAppRefreshTaskRequest(identifier: tareaFondo)
        t.earliestBeginDate = Date(timeIntervalSinceNow: 40 * 60)
        try? BGTaskScheduler.shared.submit(t)
    }

    /// Anota lo que la persona recuerda; `nil` borra la respuesta.
    func responder(_ d: Dia, _ t: Double, _ r: Despertar?) {
        var q = registro.despertares ?? [:]
        var v = (q[d] ?? []).filter { $0.t != t }
        if let r { v.append(r) }
        q[d] = v.isEmpty ? nil : v.sorted { $0.t < $1.t }
        registro.despertares = q
        recalcular()
    }

    /// Recalcula poco después del último cambio, no con cada toque.
    func recalcular() {
        tarea?.cancel()
        tarea = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            if !Task.isCancelled { await calcular() }
        }
    }

    // MARK: Hevy

    func importar(_ url: URL) {
        let permiso = url.startAccessingSecurityScopedResource()
        defer { if permiso { url.stopAccessingSecurityScopedResource() } }
        do {
            let d = try Data(contentsOf: url)
            let s = try Hevy.leer(d)
            if url.path.contains("/Inbox/") { try? FileManager.default.removeItem(at: url) }
            if s.count < sesiones.count {
                reemplazo = Reemplazo(datos: d, nuevas: s.count, actuales: sesiones.count)
            } else {
                usar(d)
            }
        } catch {
            aviso = Aviso(titulo: "No se pudo leer el archivo", texto: error.localizedDescription + " Se mantienen tus datos anteriores.")
        }
    }

    func usar(_ d: Data) {
        guard let s = try? Hevy.leer(d) else { return }
        let antes = sesiones.count
        try? d.write(to: Archivo.hevy, options: .atomic)
        sesiones = s
        let n = max(0, s.count - antes)
        aviso = Aviso(titulo: "Hevy actualizado", texto: antes == 0 ? "\(s.count) entrenamientos cargados." : n == 0 ? "No hay entrenamientos nuevos. Van \(s.count)." : "\(n) \(n == 1 ? "entrenamiento nuevo" : "entrenamientos nuevos"). Van \(s.count).")
        recalcular()
    }

    // MARK: Respaldo

    func respaldo() -> URL? {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("Respaldo Zenit.json")
        guard let d = try? JSONEncoder().encode(registro), (try? d.write(to: u, options: .atomic)) != nil else { return nil }
        return u
    }

    func restaurar(_ url: URL) {
        let permiso = url.startAccessingSecurityScopedResource()
        defer { if permiso { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url), let r = try? JSONDecoder().decode(Registro.self, from: d) else {
            aviso = Aviso(titulo: "No se pudo leer el respaldo", texto: "Se mantienen tus datos anteriores.")
            return
        }
        registro = r
        recalcular()
        aviso = Aviso(titulo: "Respaldo cargado", texto: "\(r.habitos.count) días de diario.")
    }
}
