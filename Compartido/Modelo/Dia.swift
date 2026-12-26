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

    var diaDeSemana: DiaDeSemana {
        // Calendar cuenta desde el domingo (1); aquí la semana empieza en lunes (0).
        DiaDeSemana(rawValue: (Calendar.sereno.component(.weekday, from: mediodia) + 5) % 7)!
    }

    /// Los siete días que terminan en este, del más antiguo al más reciente.
    var ultimosSiete: [Dia] {
        (-6...0).map(sumando)
    }

    /// «22 de diciembre»
    var diaYMes: String { texto("d 'de' MMMM") }

    /// «29 de dic»
    var breve: String { texto("d 'de' MMM").replacing(".", with: "") }

    /// «29»
    var numero: String { texto("d") }

    /// «lunes 21»
    var corto: String { texto("EEEE d") }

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

    private func texto(_ formato: String) -> String {
        let f = DateFormatter()
        f.calendar = .sereno
        f.locale = Locale(identifier: "es_MX")
        f.dateFormat = formato
        return f.string(from: mediodia)
    }

    private static func clave(_ p: DateComponents) -> String {
        String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }
}

enum DiaDeSemana: Int, CaseIterable, Identifiable, Sendable {
    case lunes, martes, miercoles, jueves, viernes, sabado, domingo

    var id: Int { rawValue }

    var inicial: String { ["L", "M", "X", "J", "V", "S", "D"][rawValue] }

    var nombre: String {
        ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"][rawValue]
    }

    var plural: String {
        switch self {
        case .sabado, .domingo: nombre + "s"
        default: nombre
        }
    }
}

extension Calendar {
    /// Siempre gregoriano, aunque el iPhone use otro calendario.
    static var sereno: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
}

extension String {
    var conMayuscula: String { prefix(1).uppercased() + dropFirst() }
    var conMinuscula: String { prefix(1).lowercased() + dropFirst() }
}
