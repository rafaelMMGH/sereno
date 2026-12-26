import Foundation

/// Un cambio que se puede proponer a partir de lo marcado, con aquello en lo que se basa.
struct Idea: Identifiable, Equatable, Sendable {
    enum Clase: String, Codable, Sendable { case momento, veces, porSemana, despues, pausar, nueva }

    /// Una vez que se marcó: en qué momento y a qué hora, contada desde las 0:00 de su día (la 1:30 de la madrugada es 25.5).
    struct Vez: Equatable, Sendable {
        let momento: Momento
        let hora: Double
    }

    enum Cambio: Equatable, Sendable {
        /// Pasarla al momento en que de verdad se hace.
        case momento(Momento, veces: [Vez])
        /// Pedir menos veces al día.
        case veces(Int, de: Int)
        /// De diaria a unos días por semana. Las semanas, de lunes a domingo.
        case porSemana(Int, semanas: [[Bool]])
        /// Ponerla después de otra.
        case despues(de: UUID, nombre: String, objeto: String, justo: Int, total: Int)
        /// Lleva semanas sin marcarse. Los últimos 28 días.
        case pausar(semanas: Int, dias: [Bool])
        /// Ya sale sola: quizá haya lugar para otra.
        case nueva
    }

    let actividad: UUID
    let nombre: String
    let objeto: String
    /// En el que está.
    let momento: Momento
    /// Cuántas veces se ha hecho.
    let hechas: Int
    let cambio: Cambio

    var clase: Clase {
        switch cambio {
        case .momento: .momento
        case .veces: .veces
        case .porSemana: .porSemana
        case .despues: .despues
        case .pausar: .pausar
        case .nueva: .nueva
        }
    }

    var id: String { Self.id(actividad, clase) }

    static func id(_ actividad: UUID, _ clase: Clase) -> String { "\(actividad.uuidString).\(clase.rawValue)" }
}

/// Busca ideas en lo marcado. Todo se calcula aquí mismo, con lo que ya está guardado.
struct BuscadorDeIdeas {
    private struct Suceso {
        let dia: String
        let cuando: Date
    }

    private let habitos: [Actividad]
    private let hoy: Dia
    /// La hora de cada vez en las últimas seis semanas, de la más reciente a la más vieja.
    private let sucesos: [UUID: [Suceso]]

    init(_ actividades: [Actividad], hoy: Dia) {
        habitos = actividades.filter { $0.esHabito && $0.pausa(en: hoy) == nil }.sorted { ($0.momento.orden, $0.orden) < ($1.momento.orden, $1.orden) }
        self.hoy = hoy
        let desde = hoy.sumando(-42).clave
        var todos: [(id: UUID, suceso: Suceso)] = []
        for habito in habitos {
            for marca in habito.marcas where marca.dia >= desde {
                if let cuando = marca.cuando { todos.append((habito.id, Suceso(dia: marca.dia, cuando: cuando))) }
            }
        }
        todos.sort { $0.suceso.cuando > $1.suceso.cuando }
        // Tres o más en cinco minutos es ponerse al día: esa hora no dice cuándo se hizo cada cosa.
        var sucesos: [UUID: [Suceso]] = [:]
        for (i, uno) in todos.enumerated() {
            func cerca(_ otro: (id: UUID, suceso: Suceso)) -> Bool { abs(otro.suceso.cuando.timeIntervalSince(uno.suceso.cuando)) <= 300 }
            let juntas = 1 + todos[..<i].reversed().prefix(while: cerca).count + todos[(i + 1)...].prefix(while: cerca).count
            if juntas < 3 { sucesos[uno.id, default: []].append(uno.suceso) }
        }
        self.sucesos = sucesos
    }

    /// La primera que sirva, de la más clara a la menos urgente.
    func primera(_ sirve: (Idea) -> Bool) -> Idea? {
        for buscar in [momento, veces, porSemana, despues, pausar, nueva] {
            for habito in habitos {
                if let cambio = buscar(habito) {
                    let idea = Idea(
                        actividad: habito.id, nombre: habito.nombre, objeto: habito.objeto, momento: habito.momento,
                        hechas: habito.veces, cambio: cambio
                    )
                    if sirve(idea) { return idea }
                }
            }
        }
        return nil
    }

    /// Nueve de las últimas doce veces, en otro momento.
    private func momento(_ habito: Actividad) -> Idea.Cambio? {
        let ultimas = (sucesos[habito.id] ?? []).prefix(12)
        guard !habito.todoElDia, habito.vecesAlDia == 1, ultimas.count == 12 else { return nil }
        let veces = ultimas.map { Idea.Vez(momento: .actual($0.cuando), hora: Self.hora($0.cuando)) }
        guard let otro = Momento.allCases.first(where: { m in m != habito.momento && veces.count(where: { $0.momento == m }) >= 9 }) else { return nil }
        return .momento(otro, veces: veces)
    }

    static func hora(_ fecha: Date) -> Double {
        let p = Calendar.sereno.dateComponents([.hour, .minute], from: fecha)
        return Double(p.hour! + (p.hour! < Dia.horaDeInicio ? 24 : 0)) + Double(p.minute!) / 60
    }

    /// En dos semanas casi nunca se completa, pero casi siempre se llega a un número menor.
    private func veces(_ habito: Actividad) -> Idea.Cambio? {
        let meta = habito.vecesAlDia
        guard meta > 1 else { return nil }
        let dias = Set((1...14).map { hoy.sumando(-$0).clave })
        let cuentas = habito.marcas.filter { dias.contains($0.dia) && $0.meta == meta }.map(\.cuantas)
        guard cuentas.count >= 10, cuentas.count(where: { $0 >= meta }) * 10 <= cuentas.count * 4,
              let suya = (1..<meta).last(where: { n in cuentas.count(where: { $0 >= n }) * 10 >= cuentas.count * 7 }),
              // «Todo el día» solo tiene sentido con más de una vez.
              suya > 1 || !habito.todoElDia
        else { return nil }
        return .veces(suya, de: meta)
    }

    /// Está a diario, pero las últimas cuatro semanas completas se hizo unos pocos días, parecidos entre sí.
    private func porSemana(_ habito: Actividad) -> Idea.Cambio? {
        guard habito.porSemana == nil, habito.dias.count == 7, habito.vecesAlDia == 1, seguido(habito, desde: hoy.lunes.sumando(-28))
        else { return nil }
        let hechos = Set(habito.marcas.lazy.filter(\.completa).map(\.dia))
        let semanas = (0..<4).map { s in (0..<7).map { d in hechos.contains(hoy.lunes.sumando(-28 + s * 7 + d).clave) } }
        let cuentas = semanas.map { $0.count(where: \.self) }
        let unas = Int((Double(cuentas.reduce(0, +)) / 4).rounded())
        guard (2...4).contains(unas), cuentas.allSatisfy({ abs($0 - unas) <= 1 }) else { return nil }
        return .porSemana(unas, semanas: semanas)
    }

    /// Tres de cada cuatro veces, menos de veinte minutos después de otra del mismo momento.
    private func despues(_ habito: Actividad) -> Idea.Cambio? {
        let suyas = (sucesos[habito.id] ?? []).prefix(14)
        guard !habito.todoElDia, habito.despuesDe == nil, suyas.count >= 10 else { return nil }
        let delMomento = habitos.filter { $0.momento == habito.momento && !$0.todoElDia }
        guard let lugar = delMomento.firstIndex(where: { $0.id == habito.id }) else { return nil }
        var mejor: (otra: Actividad, justo: Int, espera: Double)?
        for (i, otra) in delMomento.enumerated() where otra.id != habito.id && i != lugar - 1 && !seApoya(otra, en: habito) {
            let cuando = Dictionary((sucesos[otra.id] ?? []).map { ($0.dia, $0.cuando) }) { a, _ in a }
            let esperas = suyas.compactMap { suya in cuando[suya.dia].map { suya.cuando.timeIntervalSince($0) } }.filter { $0 > 0 && $0 <= 1200 }
            let espera = esperas.reduce(0, +) / Double(max(esperas.count, 1))
            guard esperas.count * 4 >= suyas.count * 3 else { continue }
            if mejor.map({ (esperas.count, -espera) > ($0.justo, -$0.espera) }) ?? true { mejor = (otra, esperas.count, espera) }
        }
        return mejor.map { .despues(de: $0.otra.id, nombre: $0.otra.nombre, objeto: $0.otra.objeto, justo: $0.justo, total: suyas.count) }
    }

    /// Si esa, o aquella en la que se apoya, se apoya en esta.
    private func seApoya(_ una: Actividad, en habito: Actividad) -> Bool {
        var vistas = Set<UUID>(), actual: Actividad? = una
        while let esta = actual, vistas.insert(esta.id).inserted {
            if esta.despuesDe == habito.id { return true }
            actual = habitos.first { $0.id == esta.despuesDe }
        }
        return false
    }

    /// Tres semanas sin marcarla, mientras otras sí se marcaban: si no, es que no se usó la app.
    private func pausar(_ habito: Actividad) -> Idea.Cambio? {
        let desde = hoy.sumando(-21).clave
        guard let ultima = habito.marcas.map(\.dia).max(), ultima < desde, seguido(habito, desde: hoy.sumando(-21)) else { return nil }
        let conAlgo = Set(habitos.flatMap { $0.marcas.lazy.map(\.dia).filter { $0 >= desde } })
        guard conAlgo.count >= 10 else { return nil }
        let hechos = Set(habito.marcas.map(\.dia))
        return .pausar(
            semanas: (hoy.numeroDeDia - Dia(clave: ultima).numeroDeDia) / 7,
            dias: (1...28).reversed().map { hechos.contains(hoy.sumando(-$0).clave) }
        )
    }

    /// Un hábito que ya es tuyo y casi no falla, si no se empezó otro hace poco.
    private func nueva(_ habito: Actividad) -> Idea.Cambio? {
        let haceUnMes = hoy.sumando(-28)
        guard habito.etapa == .yaEsTuyo, !habitos.contains(where: { $0.creadaEl > haceUnMes.clave }) else { return nil }
        let numero = hoy.numeroDeDia
        let cuenta = Registro(habito, hoy: hoy).cuenta((numero - 28)...(numero - 1), hoy: numero, conLoQueFaltaHoy: false)
        return cuenta.tocaban >= 8 && cuenta.parte! >= 0.85 ? .nueva : nil
    }

    /// Si existía desde ese día y no ha estado en pausa.
    private func seguido(_ habito: Actividad, desde dia: Dia) -> Bool {
        habito.inicio <= dia && !habito.pausas.contains { $0.vuelve.map { $0 > dia.clave } ?? true }
    }
}

private extension Momento {
    var orden: Int { Self.allCases.firstIndex(of: self)! }
}
