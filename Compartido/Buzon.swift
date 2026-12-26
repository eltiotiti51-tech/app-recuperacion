import Foundation

/// Lo que la app deja a la vista de los widgets. No sale del iPhone.
struct Foto: Codable {
    var resultado: Resultado
    var vistas: [String: String] = [:]
    var inicioReceso: Dia?

    func vista(_ p: Parte) -> Vista { vistas[p.rawValue].flatMap(Vista.init) ?? p.inicial }
}

enum Buzon {
    static let base = "group.cl.casanueva.zenit"

    static let carpeta: URL? = {
        let g = Firma.leer().grupo ?? base
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g)
    }()

    static func leer() -> Foto? {
        carpeta.flatMap { try? Data(contentsOf: $0.appendingPathComponent("foto.json")) }.flatMap { try? JSONDecoder().decode(Foto.self, from: $0) }
    }

    /// Verdadero si los widgets van a poder leerlo.
    @discardableResult
    static func guardar(_ r: Resultado, _ registro: Registro) -> Bool {
        guard let u = carpeta?.appendingPathComponent("foto.json") else { return false }
        var x = Foto(resultado: r)
        x.resultado.dias = r.dias.suffix(35).map { d in
            var d = d
            if d.dia != r.dias.last?.dia { d.estres = [] }
            (d.estresHoras, d.estresMinutos) = (nil, nil)
            return d
        }
        for p in Parte.allCases { x.vistas[p.rawValue] = UserDefaults.standard.string(forKey: p.clave) }
        x.inicioReceso = r.dias.last.flatMap { registro.receso($0.dia)?.desde }
        guard let d = try? JSONEncoder().encode(x) else { return false }
        return (try? d.write(to: u, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
    }

    /// Números inventados para la galería de widgets.
    static let ejemplo: Foto = {
        let hoy = Cal.dia(Date().timeIntervalSince1970), t0 = Cal.inicio(hoy)
        let rec: [Double] = [52, 71, 38, 64, 80, 58, 77], min: [Double] = [384, 450, 336, 474, 486, 414, 478]
        let esf: [Double] = [4.1, 10.8, 3.2, 12.4, 11.2, 2.6, 6.2], est: [Double] = [0.9, 1.4, 1.8, 0.7, 1.1, 1.5, 1.2]
        var r = Resultado()
        r.calculado = t0 + 11 * 3600
        for i in 0..<7 {
            let d = Cal.sumar(hoy, i - 6), a = Cal.inicio(d)
            var x = ResumenDia(dia: d)
            x.recuperacion = rec[i]
            x.esfuerzo = esf[i]
            x.estresMedio = est[i]
            x.estresBase = true
            var n = Noche(a: a + 7200, b: a + 7200 + min[i] * 60, despierto: [], origen: .salud, minutos: min[i], eficiencia: 1)
            n.puntaje = Swift.min(97, min[i] / 5.2)
            x.noche = n
            if esf[i] > 10 { x.actividades = [Actividad(a: a + 61200, b: a + 65000, nombre: "Fuerza", esfuerzo: 9, pulso: nil, estimado: false, fuerza: true, tonelaje: nil)] }
            if i == 6 {
                x.estres = [PuntoEstres(t: t0 + 40500, tipo: .quieto, valor: 1.2)]
                x.meta = Rango(bajo: 11, alto: 14)
            }
            r.dias.append(x)
        }
        r.dormirCerca = 465
        r.edad = EdadCorporal(real: 24, estimada: 23.4, ritmo: 0.9, factores: [Factor(nombre: "Fuerza", detalle: "", anos: -0.7), Factor(nombre: "Pasos", detalle: "", anos: -0.3), Factor(nombre: "Horas de sueño", detalle: "", anos: 0.4)], faltan: [], bajo: 21, alto: 26)
        return Foto(resultado: r)
    }()
}
