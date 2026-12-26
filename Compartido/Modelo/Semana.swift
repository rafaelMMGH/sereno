import Foundation

/// Una semana de lunes a domingo, contada. Dice lo que salió bien; lo que faltó no se señala.
struct Semana: Equatable, Sendable {
    /// Un hábito de los que mejor salieron.
    struct Mejor: Identifiable, Equatable, Sendable {
        let registro: Registro
        let cuenta: Cuenta
        let nota: String

        var id: UUID { registro.id }
    }

    let lunes: Dia
    /// Los siete días. Los que no han llegado no tienen nada que contar; en el de hoy sí se ve lo que falta.
    let dias: [Cuenta]
    /// La semana entera, sin restar lo que falta hoy.
    let cuenta: Cuenta
    /// Cuántas cosas más que la semana anterior. Cero si fueron menos o no hay con qué comparar.
    let mas: Int
    let mejores: [Mejor]
    /// Los dibujos de lo que se hizo, para la órbita.
    let objetos: [String]
    /// Si ya pasó el domingo.
    let termino: Bool

    static var titulo: String { String(localized: "Tu semana") }

    /// La que toca ver: desde la noche del domingo, la que termina; antes, la anterior.
    static func lunesPorVer(_ hoy: Dia, ahora: Date = .now) -> Dia {
        hoy.diaDeSemana == .domingo && Momento.actual(ahora) == .noche ? hoy.lunes : hoy.lunes.sumando(-7)
    }

    init(_ actividades: [Actividad], lunes: Dia, hoy: Dia) {
        self.init(actividades.filter(\.esHabito).map { Registro($0, hoy: hoy) }, lunes: lunes, hoy: hoy)
    }

    init(_ registros: [Registro], lunes: Dia, hoy: Dia) {
        self.lunes = lunes
        let primero = lunes.numeroDeDia, ultimo = hoy.numeroDeDia
        termino = primero + 6 < ultimo
        func contar(_ registros: [Registro], _ dias: ClosedRange<Int>, conLoQueFaltaHoy: Bool = false) -> Cuenta {
            registros.reduce(Cuenta()) { $0 + $1.cuenta(dias, hoy: ultimo, conLoQueFaltaHoy: conLoQueFaltaHoy) }
        }
        dias = (primero...(primero + 6)).map { $0 > ultimo ? Cuenta() : contar(registros, $0...$0, conLoQueFaltaHoy: true) }
        let estos = primero...max(primero, min(primero + 6, ultimo))
        let total = primero > ultimo ? Cuenta() : contar(registros, estos)
        cuenta = total

        let antes = (primero - 7)...(primero - 1)
        // Solo se compara con una semana completa.
        let hayAntes = registros.contains { $0.inicio <= antes.lowerBound }
        mas = hayAntes ? max(total.hechas - contar(registros, antes).hechas, 0) : 0

        let hechos = registros
            .map { (registro: $0, cuenta: contar([$0], estos), antes: $0.inicio <= antes.lowerBound ? contar([$0], antes).hechas : nil) }
            .filter { $0.cuenta.hechas > 0 }
            .sorted { ($0.cuenta.parte!, $0.cuenta.hechas, $0.registro.veces) > ($1.cuenta.parte!, $1.cuenta.hechas, $1.registro.veces) }
        let floja = Self.esFloja(total)
        func sube(_ una: (registro: Registro, cuenta: Cuenta, antes: Int?)) -> Int { una.antes.map { una.cuenta.hechas - $0 } ?? 0 }
        // Los dos mejores y, si alguno va subiendo, ese; si no, el que sigue.
        var elegidos = Array(hechos.prefix(2))
        let otros = hechos.dropFirst(2)
        if let tercero = otros.filter({ sube($0) > 0 }).max(by: { sube($0) < sube($1) }) ?? otros.first { elegidos.append(tercero) }
        mejores = elegidos.filter { floja || $0.cuenta.parte! >= 0.5 }.enumerated().map { i, una in
            let nota = if una.cuenta.hechas == una.cuenta.tocaban, una.cuenta.hechas > 1 {
                una.cuenta.hechas == 7 ? String(localized: "Todos los días")
                    : una.registro.tocan.isEmpty ? String(localized: "Semana cumplida") : String(localized: "Cada vez que tocaba")
            } else if sube(una) > 0 {
                String(localized: "\(sube(una)) más que la anterior")
            } else if i == 0 {
                String(localized: "Tu más constante")
            } else {
                una.registro.todoElDia ? String(localized: "Todo el día") : una.registro.momento.nombre
            }
            return Mejor(registro: una.registro, cuenta: una.cuenta, nota: nota)
        }
        var vistos = Set<String>()
        objetos = Array(hechos.map(\.registro.objeto).filter { vistos.insert($0).inserted }.prefix(4))
    }

    /// Con pocas cosas hechas no se dice de cuántas eran.
    var floja: Bool { Self.esFloja(cuenta) }

    private static func esFloja(_ cuenta: Cuenta) -> Bool { cuenta.parte ?? 0 < 0.4 }

    // MARK: Textos

    /// «Del 14 al 20 de diciembre», «Del 28 de dic al 3 de ene»
    var fechas: String {
        let domingo = lunes.sumando(6)
        guard lunes.clave.prefix(7) == domingo.clave.prefix(7) else { return String(localized: "Del \(lunes.breve) al \(domingo.breve)") }
        return FechaCivil.mesPrimero
            ? String(localized: "Del \(lunes.diaYMes) al \("\(domingo.numero)")")
            : String(localized: "Del \("\(lunes.numero)") al \(domingo.diaYMes)")
    }

    /// Lo más grande de la pantalla: «62 de 76» o «19 cosas».
    var grande: String { floja ? String(localized: "\(cuenta.hechas) cosas") : cuenta.texto }

    var debajo: String {
        if floja { return String(localized: "hechas en una semana tranquila") }
        return mas > 0 ? String(localized: "cosas hechas, \(mas) más que la anterior") : String(localized: "cosas hechas")
    }

    /// Los que más se cumplieron, de lunes (0) a domingo (6).
    var mejoresDias: [DiaDeSemana] {
        let mejor = dias.compactMap(\.parte).max() ?? 0
        guard mejor > 0 else { return [] }
        return DiaDeSemana.allCases.filter { dias[$0.rawValue].parte == mejor }
    }

    var frase: String {
        if floja {
            return termino
                ? String(localized: "Lo que faltó no se acumula. Esta semana empieza limpia.")
                : String(localized: "Lo que faltó no se acumula. La próxima semana empieza limpia.")
        }
        return delMejorDia
    }

    private var delMejorDia: String {
        if dias.reduce(Cuenta(), +).porCiento == 100 { return String(localized: "Hiciste todo lo que tocaba.") }
        let mejores = mejoresDias
        return switch mejores.count {
        case 1: String(localized: "El \(mejores[0].nombre) fue tu mejor día.")
        case 2: String(localized: "El \(mejores[0].nombre) y el \(mejores[1].nombre) fueron tus mejores días.")
        default: String(localized: "Fue una semana pareja.")
        }
    }

    var textoDelAviso: String {
        floja
            ? String(localized: "Hiciste \(cuenta.hechas) cosas. Lo que faltó no se acumula.")
            : String(localized: "Hiciste \(cuenta.hechas) de \(cuenta.tocaban) cosas.") + " " + delMejorDia
    }
}
