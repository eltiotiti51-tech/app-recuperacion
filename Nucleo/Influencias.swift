import Foundation

/// Algo del día anterior que pudo mover la recuperación. No suma ni resta puntos aparte.
struct Influencia: Identifiable {
    enum Tipo: String { case alcohol, dormir, cafeina }
    var id: String { tipo.rawValue }
    var tipo: Tipo
    var nombre: String
    var valor: String
    var texto: String
    /// Lo que muestran las noches propias.
    var noches: String

    var ficha: Ficha {
        switch tipo {
        case .alcohol: return .alcohol
        case .dormir: return .dormirTarde
        case .cafeina: return .cafeina
        }
    }
}

extension Diario {
    static let cafeCerca = "Café tarde", dormirTarde = "Dormirte después de las 2:00"
    static let horasCafe = 9.0

    /// Horas entre la última taza de ese día y quedarse dormido.
    static func horasSinCafe(_ d: Dia, _ h: Habitos?, _ n: Noche?) -> Double? {
        guard let h, let n, (h.cafeina ?? 0) > 0, let m = h.ultimaTaza else { return nil }
        let x = (n.a - Cal.inicio(d)) / 3600 - Double(m) / 60
        return x > 0 ? x : nil
    }

    /// Hora habitual de dormirse, en minutos desde las 18:00.
    static func habitualDormirse(_ dias: [ResumenDia]) -> Double? {
        let v = dias.compactMap { d in d.noche.map { Cal.minutosNoche($0.a, d.dia) } }
        return v.count >= minimo ? Est.mediana(v) : nil
    }

    /// Si hubo café a menos de 9 h de la hora habitual de dormir. Se usa la habitual y no la de esa noche,
    /// porque una trasnoche aleja el café del sueño y lo haría ver bueno.
    static func tomoTarde(_ h: Habitos, habitual: Double?) -> Bool? {
        guard let n = h.cafeina else { return nil }
        if n == 0 { return false }
        guard let habitual, let m = h.ultimaTaza else { return nil }
        return habitual - Double(m - 1080) < horasCafe * 60
    }

    static func influencias(_ r: Resultado, _ reg: Registro, _ x: ResumenDia) -> [Influencia] {
        let ayer = Cal.sumar(x.dia, -1), h = reg.habitos[ayer], q = impacto(r, reg)
        func noches(_ n: String, _ cuando: String) -> String {
            if let i = q.listos.first(where: { $0.nombre == n }) {
                return i.claro ? "\(cuando), amaneces cerca de \(F.n(abs(i.diferencia))) puntos \(i.diferencia < 0 ? "más abajo" : "más arriba"). Van \(i.con)."
                    : "\(cuando), no se ve un efecto claro en \(i.con) noches."
            }
            guard let f = q.faltan.first(where: { $0.nombre == n }) else { return "" }
            return f.con < minimo ? "\(cuando): llevas \(f.con) de \(minimo) noches para comparar." : "Para comparar, llevas \(f.sin) de \(minimo) noches sin eso."
        }
        var s: [Influencia] = []

        // Sin alcohol no hay nada que explicar: la fila aparece solo si hubo.
        if reg.seguidos.contains(.alcohol), h?.alcohol == true {
            let t = tragos(r, reg), n = h?.tragos ?? (h?.alcohol == false ? 0 : nil)
            var valor = "Falta", texto = "Anótalo en el Diario, en el día de ayer.", mias = noches("Alcohol", "Cuando tomas alcohol")
            if let n {
                valor = n == 0 ? "Nada" : "\(n) \(n == 1 ? "trago" : "tragos")"
                texto = n == 0 ? "Ayer no tomaste." : n == 1 ? "Un trago suele notarse poco." : n < 5 ? "Suele subir tu pulso y bajar tu HRV esa noche." : "Suele notarse harto en tu pulso y tu HRV."
                if n > 0, let i = gruposTragos.firstIndex(where: { $0.rango.contains(n) }), let g = t?.grupos[i] {
                    if let v = g.diferencia {
                        mias = "Con \(g.nombre) amaneces cerca de \(F.n(abs(v))) puntos \(v < 0 ? "más abajo" : "más arriba") que sin alcohol. Van \(g.noches) noches."
                        if v <= -3 { texto = "Con \(g.nombre) sueles amanecer \(F.n(-v)) puntos más abajo." }
                    } else { mias = "Con \(g.nombre) llevas \(min(g.noches, minimo)) de \(minimo) noches para comparar." }
                }
            } else if h?.alcohol == true { (valor, texto) = ("Sí", "Anota cuántos tragos para comparar mejor.") }
            s.append(Influencia(tipo: .alcohol, nombre: "Alcohol", valor: valor, texto: texto, noches: mias))
        }

        if let n = x.noche {
            let v = r.dias.filter { $0.dia < x.dia }.suffix(28).compactMap { d in d.noche.map { Cal.minutosNoche($0.a, d.dia) } }
            var texto = "Todavía faltan noches para saber cuál es tu hora habitual."
            if v.count >= minimo {
                let k = Cal.minutosNoche(n.a, x.dia) - Est.mediana(v)
                texto = abs(k) < 30 ? "Cerca de tu hora habitual." : "\(F.duracion(abs(k))) más \(k > 0 ? "tarde" : "temprano") que lo habitual."
            }
            s.append(Influencia(tipo: .dormir, nombre: "Hora de dormir", valor: F.hora(n.a), texto: texto, noches: noches(dormirTarde, "Cuando te duermes después de las 2:00")))
        }

        if reg.seguidos.contains(.cafeina) {
            var valor = "Falta", texto = "Anótala en el Diario, en el día de ayer."
            if let n = h?.cafeina {
                valor = n == 0 ? "Nada" : "\(n) \(n == 1 ? "taza" : "tazas")"
                if n == 0 { texto = "Ayer no tomaste." }
                else if h?.ultimaTaza == nil { texto = "Pon la hora de la última taza para saber si pudo influir." }
                else if let k = horasSinCafe(ayer, h, x.noche) {
                    let antes = "La última, \(F.duracion((k * 60 / 10).rounded() * 10)) antes de dormir"
                    texto = k >= 12 || (k >= horasCafe && n < 4) ? antes + ": no debería notarse."
                        : k >= horasCafe ? antes + ". Con 4 tazas o más todavía puede notarse."
                        : n == 1 && k >= 4 ? antes + ". Con una sola, los estudios no coinciden."
                        : antes + ": puede quitarte sueño profundo."
                } else { texto = "Sin la hora en que te dormiste no se puede comparar." }
            }
            s.append(Influencia(tipo: .cafeina, nombre: "Cafeína", valor: valor, texto: texto, noches: noches(cafeCerca, "Con café tarde")))
        }
        return s
    }
}

extension Estudio {
    static let cafeDosis = Estudio(autores: "Gardiner y otros, 2025", que: "Ensayo con 23 hombres jóvenes: 100 y 400 mg, a 4, 8 y 12 horas de dormir.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC11985402/")
    static let cafeResumen = Estudio(autores: "Gardiner y otros, 2023", que: "Junta 24 estudios: el café, unas 9 horas antes de dormir.", url: "https://pubmed.ncbi.nlm.nih.gov/36870101/")
    static let weibel = Estudio(autores: "Weibel y otros, 2021", que: "20 hombres acostumbrados al café: de mañana y tarde casi no cambió su sueño.", url: "https://www.nature.com/articles/s41598-021-84088-x")
    static let faust = Estudio(autores: "Faust y otros, 2020", que: "557 estudiantes: acostarse 30 minutos más tarde ya sube un poco el pulso.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7090013/")
}

extension Ficha {
    static let cafeina = Ficha(id: "cafeina", titulo: "Cafeína", resumen: "Importan la hora de la última taza y cuántas tomaste.",
        pasos: [Paso("Tapa el cansancio", "Bloquea la señal que te da sueño durante el día."), Paso("Se va lento", "En la noche queda parte de lo que tomaste en la tarde."), Paso("Quita sueño profundo", "Con 400 mg, casi 4 tazas, pasó hasta tomándolos 12 horas antes de dormir. Con 100 mg, cerca de una, no se notó ni 4 horas antes."), Paso("Una taza", "Un café de unos 250 ml, con 107 mg de cafeína.")],
        estudios: [.cafeDosis, .cafeResumen, .weibel], propio: "En Impacto, café tarde es el que tomas a menos de 9 horas de tu hora habitual de dormir. Usa la habitual para que una trasnoche no confunda la comparación.", limites: "Cada cuerpo elimina la cafeína a su ritmo, y los estudios no coinciden del todo cuando es una sola taza.")
    static let dormirTarde = Ficha(id: "dormir", titulo: "Hora de dormir", resumen: "Acostarte más tarde que lo tuyo puede dejar tu pulso más alto, aunque duermas tus horas.",
        pasos: [Paso("De dónde sale", "Del momento en que tu reloj te detectó dormido. No tienes que anotarla."), Paso("Tu hora habitual", "La del medio de tus últimas 28 noches."), Paso("Dormirte tarde", "En Impacto se comparan las noches en que te dormiste después de las 2:00.")],
        estudios: [.faust, .windred], propio: "El corte de las 2:00 y avisar desde 30 minutos de diferencia.", limites: "Muestra una relación, no una causa: esas noches también sueles dormir menos.")
}
