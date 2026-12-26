import Foundation

/// Un día de la persona, no del reloj: empieza a las 4:00, para que lo que
/// se marca de madrugada siga contando en la noche que aún no termina.
struct Dia: Hashable, Comparable, Sendable {
    static let horaDeInicio = 4

    /// «2026-12-22». Es lo que se guarda, así no depende del huso horario.
    let clave: String

    init(clave: String) {
        self.clave = clave
    }

    /// Solo si de verdad es un día: lo que llega en un enlace puede ser cualquier cosa.
    init?(escrito texto: String) {
        guard texto.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil else { return nil }
        clave = texto
        guard sumando(0) == self else { return nil }
    }

    init(fecha: Date, calendario: Calendar = .sereno) {
        var partes = calendario.dateComponents([.year, .month, .day, .hour], from: fecha)
        if partes.hour! < Self.horaDeInicio {
            let anterior = calendario.date(byAdding: .day, value: -1, to: calendario.startOfDay(for: fecha))!
            partes = calendario.dateComponents([.year, .month, .day], from: anterior)
        }
        clave = Self.clave(partes)
    }

    static func hoy(_ ahora: Date = .now) -> Dia {
        Dia(fecha: ahora)
    }

    func sumando(_ dias: Int) -> Dia {
        let calendario = Calendar.sereno
        let fecha = calendario.date(byAdding: .day, value: dias, to: mediodia)!
        return Dia(clave: Self.clave(calendario.dateComponents([.year, .month, .day], from: fecha)))
    }

    /// El mismo día del mes siguiente, o el último si ese mes es más corto.
    var unMesDespues: Dia {
        let calendario = Calendar.sereno
        let fecha = calendario.date(byAdding: .month, value: 1, to: mediodia)!
        return Dia(clave: Self.clave(calendario.dateComponents([.year, .month, .day], from: fecha)))
    }

    /// El día 1 del mes que queda a esos meses.
    func primeroDelMes(sumando meses: Int = 0) -> Dia {
        let calendario = Calendar.sereno
        let primero = calendario.date(byAdding: .day, value: 1 - numero, to: mediodia)!
        return Dia(clave: Self.clave(calendario.dateComponents([.year, .month, .day], from: calendario.date(byAdding: .month, value: meses, to: primero)!)))
    }

    /// Todos los de su mes.
    var suMes: [Dia] {
        let primero = primeroDelMes()
        return (0..<Calendar.sereno.range(of: .day, in: .month, for: mediodia)!.count).map(primero.sumando)
    }

    /// 22
    var numero: Int { Int(clave.suffix(2))! }

    /// «diciembre»
    var mes: String { texto("LLLL", "LLLL") }

    /// «Diciembre 2026»
    var mesYAnio: String { texto("LLLL yyyy", "LLLLyyyy").conMayuscula }

    var diaDeSemana: DiaDeSemana {
        // Calendar cuenta desde el domingo (1); aquí la semana empieza en lunes (0).
        DiaDeSemana(rawValue: (Calendar.sereno.component(.weekday, from: mediodia) + 5) % 7)!
    }

    /// El primer día de su semana.
    var lunes: Dia { sumando(-diaDeSemana.rawValue) }

    /// Los siete días que terminan en este, del más antiguo al más reciente.
    var ultimosSiete: [Dia] {
        (-6...0).map(sumando)
    }

    /// «22 de diciembre», «December 22»
    var diaYMes: String { texto("d 'de' MMMM", "MMMMd") }

    /// «29 de dic», «Dec 29»
    var breve: String { texto("d 'de' MMM", "MMMd").replacing(".", with: "") }

    /// Cuando es de esta semana: «29». En inglés un número suelto no se entiende, así que va con el mes.
    var cercano: String { texto("d", "MMMd") }

    /// «lunes 21», «Monday, Dec 21»
    var corto: String { texto("EEEE d", "EEEEMMMd") }

    /// «lunes 30 de noviembre», «Monday, November 30»
    var largo: String { texto("EEEE d 'de' MMMM", "EEEEMMMMd") }

    static func < (a: Dia, b: Dia) -> Bool { a.clave < b.clave }

    /// Una hora de este día. Antes de las 4:00 cae en la madrugada siguiente.
    func fecha(hora: Int, minuto: Int) -> Date {
        let calendario = Calendar.sereno
        let base = hora < Self.horaDeInicio ? sumando(1).mediodia : mediodia
        return calendario.date(bySettingHour: hora, minute: minuto, second: 0, of: base) ?? base
    }

    private var mediodia: Date {
        let n = clave.split(separator: "-").compactMap { Int($0) }
        return Calendar.sereno.date(from: DateComponents(year: n[0], month: n[1], day: n[2], hour: 12))!
    }

    /// En español, tal cual; en inglés el orden cambia con la región, así que solo se dice qué partes lleva.
    private func texto(_ espanol: String, _ partes: String) -> String {
        let f = DateFormatter()
        f.calendar = .sereno
        f.locale = .sereno
        switch Idioma.actual {
        case .espanol: f.dateFormat = espanol
        case .ingles: f.setLocalizedDateFormatFromTemplate(partes)
        }
        return f.string(from: mediodia)
    }

    private static func clave(_ p: DateComponents) -> String {
        String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }
}

enum DiaDeSemana: Int, CaseIterable, Codable, Identifiable, Sendable {
    case lunes, martes, miercoles, jueves, viernes, sabado, domingo

    var id: Int { rawValue }

    var inicial: String { Self.iniciales[rawValue] }

    /// «lunes», «Monday»
    var nombre: String { Self.nombres[rawValue] }

    var plural: String {
        switch self {
        case .sabado, .domingo: nombre + "s"
        default: Idioma.actual == .espanol ? nombre : nombre + "s"
        }
    }

    private static let iniciales = Idioma.actual == .espanol
        ? ["L", "M", "X", "J", "V", "S", "D"]
        : desdeElLunes(Calendar.enIdioma.veryShortStandaloneWeekdaySymbols)
    private static let nombres = desdeElLunes(Calendar.enIdioma.standaloneWeekdaySymbols)

    private static func desdeElLunes(_ dias: [String]) -> [String] { Array(dias[1...]) + [dias[0]] }
}

extension Calendar {
    /// Siempre gregoriano, aunque el iPhone use otro calendario.
    static var sereno: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    /// Para los nombres de los días y los meses.
    static let enIdioma: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = .sereno
        return c
    }()
}
