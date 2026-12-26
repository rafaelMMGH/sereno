import Foundation

/// Una foto de lo que toca en un momento, sin depender de la base: es lo que dibujan los widgets.
struct ResumenDeMomento: Hashable, Sendable {
    struct Cosa: Identifiable, Hashable, Sendable {
        let id: UUID
        let nombre: String
        var hecha: Bool
        /// Vacía si es solo por hoy.
        let semana: [Huella]
        /// Las veces que van y las que son.
        var cuenta = 0
        var meta = 1

        /// «2 de 6», si es de varias veces.
        var avance: String? { meta > 1 ? String(localized: "\(cuenta) de \(meta)") : nil }
    }

    let dia: Dia
    let momento: Momento
    let cosas: [Cosa]

    init(dia: Dia, momento: Momento, cosas: [Cosa]) {
        self.dia = dia
        self.momento = momento
        self.cosas = cosas
    }

    init(_ actividades: [Actividad], fecha: Date) {
        let dia = Dia(fecha: fecha), momento = Momento.actual(fecha)
        self.init(dia: dia, momento: momento, cosas: Lista(actividades, momento: momento, dia: dia).todas.map {
            Cosa(id: $0.id, nombre: $0.nombre, hecha: $0.hecha(dia), semana: $0.esHabito ? $0.semana(hasta: dia) : [], cuenta: $0.cuenta(dia), meta: $0.meta(dia))
        })
    }

    var hechas: Int { cosas.count(where: \.hecha) }
    var faltan: Int { cosas.count - hechas }
    var siguiente: Cosa? { cosas.first { !$0.hecha } }

    var estado: String {
        switch (cosas.isEmpty, faltan) {
        case (true, _): String(localized: "Nada por ahora")
        case (_, 0): String(localized: "Todo listo")
        default: String(localized: "Quedan \(faltan)")
        }
    }

    /// Las que caben: primero las que faltan y, si sobra lugar, las últimas hechas. En su orden de siempre.
    func visibles(_ lugares: Int) -> [Cosa] {
        let pendientes = cosas.filter { !$0.hecha }.prefix(lugares)
        let hechas = cosas.filter(\.hecha).suffix(lugares - pendientes.count)
        let caben = Set((pendientes + hechas).map(\.id))
        return cosas.filter { caben.contains($0.id) }
    }
}

extension Momento {
    /// Las próximas horas en que cambia el momento (o el día), después de una fecha.
    static func cambios(desde fecha: Date, cuantos: Int, calendario: Calendar = .sereno) -> [Date] {
        var cambios: [Date] = []
        var ultima = fecha
        while cambios.count < cuantos {
            let proximas = [Dia.horaDeInicio, 12, 19].compactMap {
                calendario.nextDate(after: ultima, matching: DateComponents(hour: $0, minute: 0, second: 0), matchingPolicy: .nextTime)
            }
            guard let proxima = proximas.min() else { break }
            cambios.append(proxima)
            ultima = proxima
        }
        return cambios
    }
}
