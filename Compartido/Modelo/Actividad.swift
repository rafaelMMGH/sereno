import Foundation
import SwiftData

@Model
final class Actividad {
    var id: UUID
    var nombre: String
    private var iconoClave: String?
    private var momentoClave: String
    /// Posición dentro de su momento.
    var orden: Int
    /// Días de la semana en que toca, de lunes (0) a domingo (6).
    var dias: [Int]
    /// Días que se sugirió descansar y se prefirió dejar igual.
    var descansosRechazados: [Int] = []
    var pausas: [Pausa] = []
    /// Si tiene valor, es una cosa «Solo por hoy» de ese día y no un hábito.
    private(set) var unicoDia: String?
    /// La actividad en la que se apoya («después de…»).
    var despuesDe: UUID?
    /// Minutos entre marcar esa actividad y avisar de esta. Sin valor, no avisa.
    var espera: Int?
    private(set) var creadaEl: String
    @Relationship(deleteRule: .cascade, inverse: \Marca.actividad)
    var marcas: [Marca] = []

    init(nombre: String, icono: Icono? = nil, momento: Momento, orden: Int, frecuencia: Frecuencia, despuesDe: UUID? = nil, espera: Int? = nil, hoy: Dia) {
        id = UUID()
        self.nombre = nombre
        iconoClave = icono?.rawValue
        momentoClave = momento.rawValue
        self.orden = orden
        self.despuesDe = despuesDe
        self.espera = espera
        creadaEl = hoy.clave
        switch frecuencia {
        case .diario:
            dias = DiaDeSemana.allCases.map(\.rawValue)
        case .algunosDias(let elegidos):
            dias = elegidos.map(\.rawValue).sorted()
        case .soloHoy:
            dias = []
            unicoDia = hoy.clave
        }
    }

    var momento: Momento {
        get { Momento(rawValue: momentoClave) ?? .manana }
        set { momentoClave = newValue.rawValue }
    }

    /// El que se eligió a mano. Sin él, el icono sigue al nombre.
    var iconoElegido: Icono? {
        get { iconoClave.flatMap(Icono.init) }
        set { iconoClave = newValue?.rawValue }
    }

    var icono: Icono { iconoElegido ?? .sugerido(para: nombre) }

    var esHabito: Bool { unicoDia == nil }

    func toca(_ dia: Dia) -> Bool {
        if let unicoDia { return unicoDia == dia.clave }
        if pausa(en: dia) != nil { return false }
        return dias.contains(dia.diaDeSemana.rawValue)
    }

    func pausa(en dia: Dia) -> Pausa? {
        pausas.first { $0.incluye(dia) }
    }

    func hecha(_ dia: Dia) -> Bool {
        marcas.contains { $0.dia == dia.clave }
    }

    /// Si ese día ya había algo que contar de ella.
    func existia(antesDe dia: Dia) -> Bool {
        creadaEl < dia.clave || marcas.contains { $0.dia < dia.clave }
    }

    /// Los últimos siete días, para las barritas de la fila.
    func semana(hasta dia: Dia) -> [Huella] {
        let hechos = Set(marcas.map(\.dia))
        return dia.ultimosSiete.map { d in
            hechos.contains(d.clave) ? .hecha : toca(d) ? .pendiente : .descanso
        }
    }
}

/// Un tiempo sin la actividad. El día en que vuelve ya no cuenta como pausa.
struct Pausa: Codable, Hashable, Sendable {
    let desde: String
    /// Sin valor, dura hasta que se retome.
    var vuelve: String?

    func incluye(_ dia: Dia) -> Bool {
        dia.clave >= desde && vuelve.map { dia.clave < $0 } ?? true
    }
}

/// Una vez que se hizo una actividad.
@Model
final class Marca {
    var dia: String
    /// La hora en que se marcó. Sin valor si se corrigió otro día.
    var cuando: Date?
    var actividad: Actividad?

    init(dia: Dia, actividad: Actividad, cuando: Date? = nil) {
        self.dia = dia.clave
        self.cuando = cuando
        self.actividad = actividad
    }
}

enum Frecuencia: Hashable, Sendable {
    case diario
    case algunosDias(Set<DiaDeSemana>)
    case soloHoy
}

enum Huella: Sendable {
    case hecha, pendiente, descanso
}
