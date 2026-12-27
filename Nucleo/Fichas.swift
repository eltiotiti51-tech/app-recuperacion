import Foundation

struct Estudio: Hashable {
    var autores: String
    var que: String
    var url: String

    static let kaminsky = Estudio(autores: "Kaminsky y otros, 2015", que: "Tabla por edad con 7.783 pruebas en trotadora.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC4919021/")
    static let kodama = Estudio(autores: "Kodama y otros, 2009", que: "Riesgo de morir 13 % menor por cada 3,5 puntos más.", url: "https://pubmed.ncbi.nlm.nih.gov/19454641/")
    static let lambe = Estudio(autores: "Lambe y otros, 2025", que: "Apple Watch contra laboratorio en 28 personas.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/")
    static let apple = Estudio(autores: "Apple", que: "Cómo y cuándo lo estima el reloj.", url: "https://support.apple.com/108790")
    static let spiegelhalter = Estudio(autores: "Spiegelhalter, 2016", que: "Fórmula para pasar de riesgo a años.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC4974726/")
    static let momma = Estudio(autores: "Momma y otros, 2022", que: "Entrenar fuerza se asocia a un riesgo entre 10 y 17 % menor.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC9209691/")
    static let cdcFuerza = Estudio(autores: "CDC, 2022", que: "Cuántos hombres de 18 a 44 años entrenan fuerza en EE. UU.", url: "https://www.cdc.gov/mmwr/volumes/71/wr/mm7118a6.htm")
    static let cdcActividad = Estudio(autores: "CDC, 2022", que: "Cuántos adultos cumplen la actividad recomendada en EE. UU.", url: "https://www.cdc.gov/nchs/products/databriefs/db443.htm")
    static let paluch = Estudio(autores: "Paluch y otros, 2022", que: "Pasos diarios y mortalidad en 15 grupos de personas.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC9289978/")
    static let garcia = Estudio(autores: "Garcia y otros, 2023", que: "Riesgo 31 % menor con 150 minutos por semana que sin actividad.", url: "https://pubmed.ncbi.nlm.nih.gov/36854652/")
    static let zhang = Estudio(autores: "Zhang y otros, 2016", que: "Riesgo 9 % mayor por cada 10 latidos más en reposo.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC4754196/")
    static let quer = Estudio(autores: "Quer y otros, 2020", que: "Pulso en reposo de 92.457 personas: 65 en promedio, y estable en cada una.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7001906/")
    static let yin = Estudio(autores: "Yin y otros, 2017", que: "Bajo 7 horas, riesgo 6 % mayor por cada hora menos.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC5634263/")
    static let windred = Estudio(autores: "Windred y otros, 2024", que: "Dormir a horas parecidas se asocia a menos riesgo, en 60.977 personas.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC10782501/")
    static let watson = Estudio(autores: "Watson y otros, 2015", que: "Consenso médico: 7 horas o más para adultos de 18 a 60 años.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC4434546/")
    static let nsf = Estudio(autores: "National Sleep Foundation", que: "De 7 a 9 horas entre los 18 y los 25 años.", url: "https://pubmed.ncbi.nlm.nih.gov/29073412/")
    static let granero = Estudio(autores: "Granero-Gallegos y otros, 2020", que: "Entrenar según la HRV mejoró un poco el VO₂ máx.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7663087/")
    static let ais = Estudio(autores: "Instituto Australiano del Deporte", que: "Guía para medir la HRV y compararla con uno mismo.", url: "https://www.ais.gov.au/__data/assets/pdf_file/0013/1130260/HRV-BPG_FINAL.pdf")
    static let edwards = Estudio(autores: "Método de Edwards", que: "Minutos en cada zona por 1, 2, 3, 4 o 5, sumados.", url: "https://www.thieme-connect.de/products/ejournals/pdf/10.1055/s-0043-118650.pdf")
    static let tanaka = Estudio(autores: "Tanaka y otros, 2001", que: "Pulso máximo según la edad: 208 − 0,7 × edad.", url: "https://pubmed.ncbi.nlm.nih.gov/11153730/")
    static let pietila = Estudio(autores: "Pietilä y otros, 2018", que: "4.098 personas: a más alcohol, más pulso y menos HRV al dormir.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC5878366/")
    static let grosicki = Estudio(autores: "Grosicki y otros, 2026", que: "5 millones de días con pulsera. Lo financió WHOOP.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC12970902/")
    static let vino = Estudio(autores: "Vino tinto y alcohol puro, 2010", que: "Dos tragos subieron el pulso casi igual con los dos.", url: "https://pubmed.ncbi.nlm.nih.gov/20418480/")
    static let gardiner = Estudio(autores: "Gardiner y otros, 2025", que: "El sueño REM empeora desde unos dos tragos.", url: "https://research.monash.edu/en/publications/the-effect-of-alcohol-on-subsequent-sleep-in-healthy-adults-a-sys/")
    static let kim = Estudio(autores: "Kim y otros, 2018", que: "La HRV cambia con el estrés, en 37 publicaciones.", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC5900369/")
}

/// Lo que muestra cada ⓘ: cómo se calcula, qué estudios lo respaldan y qué decidió Zenit.
struct Ficha: Identifiable {
    struct Paso: Hashable { var titulo: String; var texto: String; init(_ a: String, _ b: String) { (titulo, texto) = (a, b) } }
    var id: String
    var titulo: String
    var resumen: String
    var pasos: [Paso]
    var estudios: [Estudio] = []
    /// Lo que no sale de un estudio.
    var propio: String
    var limites = ""
}

extension Ficha {
    static let recuperacion = Ficha(id: "recuperacion", titulo: "Recuperación", resumen: "Compara tu mañana con tus propios días anteriores, no con otras personas.",
        pasos: [Paso("HRV", "Más alta que lo tuyo suma; más baja resta. Pesa la mitad si la mides al despertar."), Paso("Pulso en reposo", "Más bajo que lo tuyo suma."), Paso("Sueño", "Usa el puntaje de la noche. Con 75 no suma ni resta."), Paso("Un día normal", "Con todo en lo habitual da 60. Si falta una parte, las otras pesan más.")],
        estudios: [.granero, .ais, .quer], propio: "Cuánto pesa cada parte y los cortes de 34 y 67. Ningún estudio valida este puntaje como tal.", limites: "No es un diagnóstico. Si te sientes mal, hazle caso a tu cuerpo.")
    static let sueno = Ficha(id: "sueno", titulo: "Puntaje de sueño", resumen: "Junta cuánto dormiste, qué tan parejos son tus horarios y cuánto estuviste despierto.",
        pasos: [Paso("50 %: horas", "Lo que dormiste dividido por lo que necesitabas."), Paso("30 %: regularidad", "Cuánto varían la hora de dormirte y la de despertar en 7 días. Cada hora de variación quita 18 puntos."), Paso("20 %: eficiencia", "Qué parte de la noche estuviste dormido.")],
        estudios: [.watson, .nsf, .windred], propio: "Los pesos de 50, 30 y 20 %, y cómo se detecta la noche con tu pulso y tus pasos.", limites: "El reloj no siempre nota los ratos despierto y no mide etapas del sueño.")
    static let deuda = Ficha(id: "deuda", titulo: "Meta y deuda de sueño", resumen: "La meta parte en 8 horas. La deuda suma solo lo que duermes bajo 7.",
        pasos: [Paso("Meta: 8 h", "Sube hasta 45 min después de un día de esfuerzo alto y hasta 45 min si tienes deuda. La siesta la baja."), Paso("Bajo 7 h, se suma", "Con 6 h 30 la deuda sube 30 min."), Paso("Entre 7 y 8 h", "No suma ni resta."), Paso("Sobre 8 h, se paga", "Lo que sobra descuenta la deuda, pero no se guarda para después.")],
        estudios: [.watson, .nsf], propio: "Partir en 8 horas, contar 14 noches y los minutos extra por esfuerzo o deuda.", limites: "La necesidad cambia entre personas. Si duermes 7 horas y andas con sueño, puede que necesites más.")
    static let signos = Ficha(id: "signos", titulo: "Signos de la noche", resumen: "Avisa cuando varias medidas se apartan juntas de lo tuyo.",
        pasos: [Paso("Tu rango", "Sale de tus noches anteriores: donde cae la mayoría."), Paso("Aviso", "Aparece con dos o más signos hacia el lado del cansancio.")],
        estudios: [.quer], propio: "El ancho del rango y pedir dos signos para avisar.", limites: "No distingue entre una mala noche, alcohol, cansancio o una enfermedad.")
    static let esfuerzo = Ficha(id: "esfuerzo", titulo: "Esfuerzo", resumen: "Cuánto trabajó tu corazón en el día, de 0 a 21.",
        pasos: [Paso("Carga", "Minutos en zona 1 × 1, zona 2 × 2, y así hasta zona 5 × 5."), Paso("Escala de 0 a 21", "Sube rápido al principio y cada vez cuesta más, para que un día muy largo no se salga."), Paso("Meta", "4 + 0,11 × tu recuperación, con 1,5 de margen."), Paso("Sin pulso", "Si un entrenamiento no tiene pulso, la carga se estima por su duración.")],
        estudios: [.edwards], propio: "La escala de 0 a 21 y la meta según tu recuperación.", limites: "Las pesas suben poco el pulso, así que se ven más suaves de lo que son.")
    static func zonas(_ maximo: Double) -> Ficha {
        Ficha(id: "zonas", titulo: "Zonas de pulso", resumen: "Cada zona es un tramo de tu pulso máximo, que hoy es \(F.n(maximo)).",
              pasos: (1...5).map { i in let l = Motor.limites(i, maximo); return Paso("Zona \(i)", l.alto.map { "De \(l.bajo) a \($0) latidos" } ?? "Desde \(l.bajo) latidos") }
                + [Paso("Pulso máximo", "208 − 0,7 × edad, o lo más alto que ha medido tu reloj si es mayor.")],
              estudios: [.edwards, .tanaka], propio: "Usar el quinto valor más alto, para que una lectura mala no fije el máximo.", limites: "La fórmula puede fallar por 10 latidos o más. Si te mediste el máximo, ponlo en Ajustes.")
    }
    static let estres = Ficha(id: "estres", titulo: "Estrés", resumen: "Qué tan alto está tu pulso estando quieto, contra lo tuyo, de 0 a 3.",
        pasos: [Paso("Cada 15 minutos", "Toma tu pulso solo si estás despierto y quieto. Caminar o entrenar no cuenta."), Paso("Contra lo tuyo", "Lo compara con tus ratos quietos de los 14 días anteriores."), Paso("HRV", "Si hay lecturas cerca, una HRV alta lo baja y una baja lo sube.")],
        estudios: [.kim], propio: "La escala de 0 a 3 y los cortes de bajo, medio y alto.", limites: "El café, el calor, la fiebre o una comida grande también lo suben. No mide emociones ni diagnostica.")
    static let alcohol = Ficha(id: "alcohol", titulo: "Alcohol", resumen: "Importa cuánto alcohol tomas, no si viene de una cerveza o de un destilado.",
        pasos: [Paso("Un trago", "Cerca de 13 g de alcohol: lo que tiene una cerveza de 330 ml."), Paso("Contra tus noches sin alcohol", "Compara cómo amaneces después de 1 o 2, 3 o 4, y 5 o más tragos, en 90 días."), Paso("No resta puntos", "Tu HRV, tu pulso y tu sueño ya muestran el efecto. Restar otra vez sería contarlo doble.")],
        estudios: [.pietila, .grosicki, .vino, .gardiner], propio: "Los tres grupos y pedir 5 noches en cada uno.", limites: "Muestra una relación, no una causa: esas noches también sueles dormir menos.")
    static let edad = Ficha(id: "edad", titulo: "Edad corporal", resumen: "A qué edad equivalen tus hábitos y tu estado físico, según estudios de riesgo.",
        pasos: [Paso("años = 10 × ln(riesgo)", "Un riesgo 10 % mayor equivale a cerca de 1 año más."), Paso("Cada factor", "Se compara con el promedio de tu edad o del estudio, y se suman los años."), Paso("El rango", "Junta la incertidumbre de cada dato. Dos de cada tres veces lo real cae adentro."), Paso("Lo que falta", "No suma ni resta, pero ensancha el rango.")],
        estudios: [.spiegelhalter, .kaminsky, .kodama], propio: "Qué factores usar, un tope de 1,5 años para los hábitos y no contar los días de receso.", limites: "Los estudios siguen sobre todo a adultos mayores, y la fórmula está mejor respaldada desde los 30 años. Son asociaciones, no causas, y las tablas son de hombres. No es una medida médica.")
    static let ritmo = Ficha(id: "ritmo", titulo: "Ritmo", resumen: "Compara tus últimos 30 días con tus 6 meses.",
        pasos: [Paso("1,0x", "Vas igual que en los últimos 6 meses."), Paso("Sobre 1,0x", "Este mes tus hábitos suman más años que tu promedio."), Paso("En receso", "Se detiene, para no confundir descanso con descuido.")],
        propio: "Toda la escala. No mide cuánto envejeces: solo si vas mejor o peor que antes.")

    /// La ficha de un factor de Edad corporal, con los números de la persona.
    static func factor(_ f: Factor, _ e: EdadCorporal) -> Ficha {
        let id = "factor-" + f.nombre, v = f.valor ?? 0, a = F.signo(f.anos, 1) + " años"
        let cuenta = e.factores.contains { $0.nombre == f.nombre }
        let hoy = cuenta ? "Hoy: \(a)" : "Hoy no cuenta"
        switch f.nombre {
        case "VO₂ máx.":
            let mitad = Edad.mitad(e.real)
            var p = [Paso("10 × ln(0,87) × diferencia ÷ 3,5", "La diferencia es contra la mitad de los hombres de tu edad: \(F.n(mitad, 1)).")]
            if cuenta { p.append(Paso(hoy, "Completa serían \(F.signo(f.bruto ?? f.anos, 1)). Cuenta en parte, porque el reloj se equivoca y la lectura pierde valor con los meses.")) }
            else { p.append(Paso(hoy, "Hace falta una lectura del último año.")) }
            p.append(Paso("De dónde sale", "El reloj mira cuánto sube tu pulso al caminar o correr al aire libre con él puesto. En bicicleta no lo estima."))
            return Ficha(id: id, titulo: f.nombre, resumen: f.valor.map { "Mejor que cerca del \(F.n(Edad.percentil($0, e.real))) % de los hombres de tu edad." } ?? "Es el oxígeno que tu cuerpo puede usar al máximo esfuerzo.",
                         pasos: p, estudios: [.kaminsky, .kodama, .lambe, .apple, .spiegelhalter], propio: "Cuánto pierde de valor la lectura con los meses y no usarla después de un año.",
                         limites: "Contra un laboratorio, el reloj marcó en promedio 6 puntos menos, con mucha diferencia entre personas.")
        case "Fuerza":
            return Ficha(id: id, titulo: f.nombre, resumen: f.detalle + ".", pasos: [Paso("10 × ln(0,865 ÷ 0,94)", "0,865 es el riesgo de quien entrena fuerza contra quien no. 0,94 es el del hombre promedio, porque el 44,5 % también entrena."), Paso(hoy, "El beneficio llega a su máximo entre 30 y 60 minutos por semana. Entrenar más no resta más años.")],
                         estudios: [.momma, .cdcFuerza, .spiegelhalter], propio: "Usar el punto medio del estudio, 13,5 %, y contar completo desde 30 minutos.", limites: "Que no reste más años no significa que entrenar más no sirva: ganas fuerza y músculo igual.")
        case "Pasos":
            return Ficha(id: id, titulo: f.nombre, resumen: f.detalle + ".", pasos: [Paso("Riesgo según tus pasos", "3.553: 1,00 · 5.801: 0,60 · 7.842: 0,55 · 10.901: 0,47. Entre medio se interpola."), Paso("Contra 6.800", "El punto medio de las personas del estudio."), Paso(cuenta ? hoy : "Hoy no cuenta aparte", cuenta ? "Pedalear y hacer pesas casi no suman pasos." : f.detalle + ".")],
                         estudios: [.paluch, .spiegelhalter], propio: "Un tope de 1,5 años, y no contar pasos y actividad a la vez, porque miden casi lo mismo.", limites: "Solo cuenta los pasos con el iPhone o el reloj encima.")
        case "Actividad":
            return Ficha(id: id, titulo: f.nombre, resumen: f.detalle + ".", pasos: [Paso("Minutos en zona 2 o más", "Los de zona 4 y 5 valen el doble."), Paso("Riesgo", "0,69 con 150 minutos por semana, contra nada de actividad."), Paso(hoy, cuenta ? "Reemplaza a los pasos." : "Hace falta usar el reloj al menos 6 de cada 10 días. Mientras tanto se usan los pasos.")],
                         estudios: [.garcia, .cdcActividad, .spiegelhalter], propio: "Contar los minutos solo por tu pulso y no sumar más allá de 150.")
        case "Pulso en reposo":
            return Ficha(id: id, titulo: f.nombre, resumen: f.detalle + ".", pasos: [Paso("10 × ln(1,09) × (tu pulso − 65) ÷ 10", "65 es el promedio de 92.457 personas."), Paso(hoy, cuenta ? "Promedio de 6 meses." : "Hacen falta 30 días con lectura."), Paso("Si Salud no lo calculó", "Zenit usa lo más bajo de tu pulso mientras duermes o estás quieto.")],
                         estudios: [.zhang, .quer, .spiegelhalter], propio: "Cómo se calcula cuando Salud no lo trae.", limites: "Los deportistas de resistencia suelen tenerlo más bajo.")
        case "Horas de sueño":
            return Ficha(id: id, titulo: f.nombre, resumen: f.detalle + ".", pasos: [Paso("10 × ln(1,06) × horas bajo 7", "Cada hora menos de sueño suma cerca de 0,6 años."), Paso(hoy, cuenta ? "Promedio de 6 meses." : "Hacen falta 30 noches con el reloj.")],
                         estudios: [.yin, .watson, .spiegelhalter], propio: "No sumar años por dormir más de 7 horas, aunque el estudio también lo asocia a más riesgo: suele deberse a enfermedades.")
        default:
            return Ficha(id: id, titulo: f.nombre, resumen: f.valor == nil ? f.detalle + "." : "Tu índice es \(F.n(v)) de 100.", pasos: [Paso("Índice de regularidad", "En qué parte del día estás igual que 24 horas antes, dormido o despierto."), Paso("Contra 81", "El punto medio de las personas del estudio."), Paso(hoy, cuenta ? "Promedio de 6 meses." : "Hacen falta 20 pares de noches seguidas.")],
                         estudios: [.windred, .spiegelhalter], propio: "Un tope de 1,5 años. Las siestas no se incluyen.", limites: "Ese estudio se hizo con personas de 63 años en promedio.")
        }
    }

    static func todas(_ e: EdadCorporal?, maximo: Double) -> [Ficha] {
        [recuperacion, sueno, deuda, signos, esfuerzo, zonas(maximo), estres, alcohol, edad, ritmo, cafeina, dormirTarde] + (e.map { x in (x.factores + (x.fuera ?? [])).map { factor($0, x) } } ?? [])
    }
}
