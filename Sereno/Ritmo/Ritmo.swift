import Foundation

/// El periodo que se mira en Ritmo. Siempre termina hoy: así nunca empieza vacío.
enum Rango: String, CaseIterable, Identifiable, Sendable {
    case dia, semana, mes, todo

    var id: Self { self }

    var nombre: String { String(localized: periodo) }

    /// El título del puntaje.
    var titulo: String { String(localized: puntaje) }

    private var periodo: String.LocalizationValue {
        switch self {
        case .dia: "Diario"
        case .semana: "Semanal"
        case .mes: "Mensual"
        case .todo: "Todo"
        }
    }

    private var puntaje: String.LocalizationValue {
        switch self {
        case .dia: "Tu ritmo de hoy"
        case .semana: "Tu ritmo de la semana"
        case .mes: "Tu ritmo del mes"
        case .todo: "Tu ritmo general"
        }
    }
}

/// Una columna de la gráfica.
struct Columna: Identifiable, Equatable, Sendable {
    let id: Int
    /// «X», «19–25» o «Dic»
    let rotulo: String
    /// «Miércoles 23», para quien la toca o la escucha.
    let nombre: String
    let cuenta: Cuenta
    /// La que incluye hoy.
    let actual: Bool
    /// Hoy y sin nada hecho: un «0%» se leería como un regaño.
    let sinEmpezar: Bool
}

/// Un hábito que destaca en el periodo.
struct Destacado: Identifiable, Equatable, Sendable {
    let registro: Registro
    let dato: String
    var unidad = ""
    let nota: String

    var id: UUID { registro.id }
}

/// Todo lo que se cuenta en la pantalla de Ritmo.
struct Ritmo: Equatable, Sendable {
    /// Cómo se dibuja un solo hábito. Un día es sí o no, y eso no se lee bien en barras.
    enum Forma { case uno, fichas, calendario, barras }

    let registros: [Registro]
    let rango: Rango
    let hoy: Int

    init(_ registros: [Registro], rango: Rango, hoy: Dia) {
        self.registros = registros
        self.rango = rango
        self.hoy = hoy.numeroDeDia
    }

    var dias: ClosedRange<Int> {
        switch rango {
        case .dia: hoy...hoy
        case .semana: (hoy - 6)...hoy
        case .mes: (hoy - 27)...hoy
        case .todo: min(registros.map(\.inicio).min() ?? hoy, hoy)...hoy
        }
    }

    var sinMarcas: Bool { registros.allSatisfy { $0.hechos.isEmpty && $0.partes.isEmpty } }

    // MARK: Puntaje

    func cuenta(_ registros: [Registro]) -> Cuenta { cuenta(registros, dias) }

    func cuenta(_ registro: Registro) -> Cuenta { cuenta([registro], dias) }

    private func cuenta(_ registros: [Registro], _ dias: ClosedRange<Int>) -> Cuenta {
        // En «Diario» se ve lo que falta. En los demás, lo que falta de hoy no resta.
        registros.reduce(Cuenta()) { $0 + $1.cuenta(dias, hoy: hoy, conLoQueFaltaHoy: rango == .dia) }
    }

    /// El de todos los hábitos, sin importar cuál se esté mirando.
    var puntaje: Cuenta { cuenta(registros) }

    var frase: String {
        if sinMarcas { return String(localized: "Empieza con lo primero que marques.") }
        let total = puntaje
        if rango == .dia { return total.tocaban == 0 ? String(localized: "Hoy no te toca nada.") : String(localized: "Llevas \(total.hechas) de \(total.tocaban) hábitos.") }
        if total.parte ?? 0 == 0 { return String(localized: "Retoma cuando quieras.") }
        let partes = Momento.allCases.compactMap { m in cuenta(registros.filter { $0.momento == m }).parte.map { (m, $0) } }
        let mejor = partes.max { $0.1 < $1.1 }!
        guard partes.count > 1, partes.count(where: { $0.1 == mejor.1 }) == 1 else {
            return partes.count > 1 ? String(localized: "Vas parejo todo el día.") : String(localized: "Hiciste \(total.hechas) de \(total.tocaban) cosas.")
        }
        return switch mejor.0 {
        case .manana: String(localized: "Tus mañanas van por delante.")
        case .tarde: String(localized: "Tus tardes van por delante.")
        case .noche: String(localized: "Tus noches van por delante.")
        }
    }

    // MARK: Fechas

    /// «19 dic 2026 – 25 dic 2026»
    var fechas: String {
        let fin = FechaCivil(dias.upperBound).completa
        if rango == .dia { return FechaCivil.semana(hoy).nombre.conMayuscula + (FechaCivil.mesPrimero ? ", " : " ") + fin }
        return dias.count == 1 ? fin : FechaCivil(dias.lowerBound).completa + " – " + fin
    }

    // MARK: Gráfica

    /// Hoy por momentos del día; una semana por días; un mes por semanas. «Todo» se agrupa según cuánto haya.
    func columnas(_ registros: [Registro]) -> [Columna] {
        if rango == .dia {
            return Momento.allCases.enumerated().map { i, momento in
                columna(i, momento.nombre, momento.nombre, registros.filter { $0.momento == momento }, dias)
            }
        }
        return tramos.enumerated().map { i, tramo in columna(i, tramo.rotulo, tramo.nombre, registros, tramo.dias) }
    }

    private func columna(_ id: Int, _ rotulo: String, _ nombre: String, _ registros: [Registro], _ dias: ClosedRange<Int>) -> Columna {
        let soloHoy = dias == hoy...hoy
        let cuenta = registros.reduce(Cuenta()) { $0 + $1.cuenta(dias, hoy: hoy, conLoQueFaltaHoy: soloHoy) }
        return Columna(
            id: id, rotulo: rotulo, nombre: nombre, cuenta: cuenta,
            actual: rango != .dia && dias.contains(hoy), sinEmpezar: soloHoy && cuenta.parte ?? 0 == 0
        )
    }

    private typealias Tramo = (rotulo: String, nombre: String, dias: ClosedRange<Int>)

    private var tramos: [Tramo] {
        switch dias.count {
        case ...7: porDias
        case ...49: porSemanas
        default: porMeses
        }
    }

    private var porDias: [Tramo] {
        dias.map { dia in
            let semana = FechaCivil.semana(dia)
            return dia == hoy
                ? (String(localized: "Hoy"), String(localized: "Hoy"), dia...dia)
                : (semana.inicial, "\(semana.nombre.conMayuscula) \(FechaCivil(dia).dia)", dia...dia)
        }
    }

    /// De siete en siete, y la última termina hoy.
    private var porSemanas: [Tramo] {
        let cuantas = (dias.count + 6) / 7
        return (0..<cuantas).map { i in
            let fin = hoy - 7 * (cuantas - 1 - i), inicio = max(fin - 6, dias.lowerBound)
            let a = FechaCivil(inicio), b = FechaCivil(fin)
            // El mes se dice una vez: «del 19 al 25 dic», «Dec 19 to 25».
            let unMes = a.mes == b.mes
            let del = unMes && !FechaCivil.mesPrimero ? "\(a.dia)" : a.corta
            let al = unMes && FechaCivil.mesPrimero ? "\(b.dia)" : b.corta
            return (inicio == fin ? "\(b.dia)" : "\(a.dia)–\(b.dia)", String(localized: "Del \(del) al \(al)"), inicio...fin)
        }
    }

    private var porMeses: [Tramo] {
        var tramos: [Tramo] = []
        var inicio = dias.lowerBound
        while inicio <= hoy {
            let f = FechaCivil(inicio)
            var fin = inicio
            while fin < hoy, FechaCivil(fin + 1).mes == f.mes { fin += 1 }
            let mes = f.nombreDelMes.conMayuscula
            let nombre = f.anio == FechaCivil(hoy).anio ? mes : String(localized: "\(mes) de \(String(f.anio))")
            tramos.append((f.mesCorto.conMayuscula, nombre, inicio...fin))
            inicio = fin + 1
        }
        return tramos
    }

    func forma(_ registro: Registro) -> Forma {
        switch rango {
        case .dia: .uno
        case .semana: .fichas
        case .mes: .calendario
        case .todo: dias.count <= 7 ? .fichas : dias.count <= 28 ? .calendario : .barras
        }
    }

    /// Los días de las fichas (siete) o del calendario (cuatro semanas).
    func diasSueltos(_ registro: Registro) -> [Int] {
        Array((forma(registro) == .fichas ? hoy - 6 : hoy - 27)...hoy)
    }

    // MARK: Destacados

    /// El más constante y el que va subiendo. Hoy solo no alcanza para destacar nada.
    func destacados(_ registros: [Registro]) -> [Destacado] {
        guard rango != .dia else { return [] }
        let largo = dias.count
        let antes = (dias.lowerBound - largo)...(dias.lowerBound - 1)
        let todos = registros.filter { $0.enPausa == nil }
            .map { (registro: $0, ahora: cuenta($0), antes: cuenta([$0], antes)) }
            .filter { $0.ahora.tocaban > 1 && $0.ahora.hechas > 0 }
            .sorted {
                ($0.ahora.parte!, $0.ahora.hechas, $0.registro.veces) > ($1.ahora.parte!, $1.ahora.hechas, $1.registro.veces)
            }
        guard let primero = todos.first else { return [] }
        let otros = todos.dropFirst()
        var destacados = [Destacado(registro: primero.registro, dato: primero.ahora.texto, nota: String(localized: "Más constante"))]

        if rango == .todo {
            if let muchas = otros.max(by: { $0.registro.veces < $1.registro.veces }) {
                let veces = muchas.registro.veces
                destacados.append(Destacado(
                    registro: muchas.registro, dato: "\(veces)",
                    unidad: veces == 1 ? String(localized: "vez") : String(localized: "veces"), nota: String(localized: "Con más veces")
                ))
            }
            return destacados
        }
        // Solo se compara con un periodo completo: si no, todo lo nuevo iría «subiendo».
        let sube = otros
            .filter { $0.registro.inicio <= antes.lowerBound && $0.antes.tocaban >= $0.ahora.tocaban && $0.ahora.hechas > $0.antes.hechas }
            .max { $0.ahora.hechas - $0.antes.hechas < $1.ahora.hechas - $1.antes.hechas }
        if let sube {
            let mas = sube.ahora.hechas - sube.antes.hechas
            destacados.append(Destacado(
                registro: sube.registro, dato: "+\(mas)",
                unidad: mas == 1 ? String(localized: "día más") : String(localized: "días más"), nota: String(localized: "Va subiendo")
            ))
        } else if let segundo = otros.first {
            destacados.append(Destacado(registro: segundo.registro, dato: segundo.ahora.texto, nota: String(localized: "Muy constante")))
        }
        return destacados
    }
}
