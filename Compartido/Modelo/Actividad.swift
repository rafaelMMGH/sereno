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
    /// Cuántos días a la semana, los que sean. Con valor, `dias` los lleva todos.
    var porSemana: Int?
    /// Cuántas veces hay que hacerla en un día para darla por hecha.
    var vecesAlDia: Int = 1
    /// Sale en los tres momentos con la misma cuenta. Para contarla y avisar es de la noche, que es cuando se acaba el día.
    private(set) var todoElDia: Bool = false
    /// Días que se sugirió descansar y se prefirió dejar igual.
    var descansosRechazados: [Int] = []
    var pausas: [Pausa] = []
    /// Si tiene valor, es una cosa «Solo por hoy» de ese día y no un hábito.
    private(set) var unicoDia: String?
    /// La actividad en la que se apoya («después de…»).
    var despuesDe: UUID?
    /// Minutos entre marcar esa actividad y avisar de esta. Sin valor, no avisa.
    var espera: Int?
    var creadaEl: String
    @Relationship(deleteRule: .cascade, inverse: \Marca.actividad)
    var marcas: [Marca] = []

    init(nombre: String, icono: Icono? = nil, momento: Momento, orden: Int, frecuencia: Frecuencia, vecesAlDia: Int = 1, despuesDe: UUID? = nil, espera: Int? = nil, hoy: Dia) {
        id = UUID()
        self.nombre = nombre
        iconoClave = icono?.rawValue
        momentoClave = momento.rawValue
        self.orden = orden
        self.despuesDe = despuesDe
        self.espera = espera
        self.vecesAlDia = vecesAlDia
        creadaEl = hoy.clave
        switch frecuencia {
        case .diario:
            dias = DiaDeSemana.allCases.map(\.rawValue)
        case .algunosDias(let elegidos):
            dias = elegidos.map(\.rawValue).sorted()
        case .porSemana(let veces):
            dias = DiaDeSemana.allCases.map(\.rawValue)
            porSemana = veces
        case .soloHoy:
            dias = []
            unicoDia = hoy.clave
        }
    }

    /// Una igual, con todas sus marcas, para llevarla a otra base.
    init(igualA otra: Actividad) {
        id = otra.id
        nombre = otra.nombre
        iconoClave = otra.iconoClave
        momentoClave = otra.momentoClave
        orden = otra.orden
        dias = otra.dias
        porSemana = otra.porSemana
        vecesAlDia = otra.vecesAlDia
        todoElDia = otra.todoElDia
        descansosRechazados = otra.descansosRechazados
        pausas = otra.pausas
        unicoDia = otra.unicoDia
        despuesDe = otra.despuesDe
        espera = otra.espera
        creadaEl = otra.creadaEl
    }

    /// El suyo. Lo de todo el día es de la noche.
    var momento: Momento { Momento(rawValue: momentoClave) ?? .manana }

    /// Sin valor, todo el día.
    func mover(a momento: Momento?) {
        todoElDia = momento == nil
        momentoClave = (momento ?? .noche).rawValue
    }

    /// Si se ve en ese momento.
    func sale(en momento: Momento) -> Bool { todoElDia || self.momento == momento }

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
        // Cumplida la semana, descansa hasta el lunes.
        if let porSemana { return hechas(enLaSemanaDe: dia, antes: true) < porSemana }
        return dias.contains(dia.diaDeSemana.rawValue)
    }

    func pausa(en dia: Dia) -> Pausa? {
        pausas.first { $0.incluye(dia) }
    }

    /// Todas las veces de ese día.
    func hecha(_ dia: Dia) -> Bool {
        marcas.contains { $0.dia == dia.clave && $0.completa }
    }

    /// Cuántas veces van ese día. Si la app y un widget marcaran lo mismo a la vez, cuenta una sola.
    func cuenta(_ dia: Dia) -> Int {
        marcas.lazy.filter { $0.dia == dia.clave }.map(\.cuantas).max() ?? 0
    }

    /// Las que se pedían ese día: cambiarlas después no toca lo que ya pasó.
    func meta(_ dia: Dia) -> Int {
        marcas.first { $0.dia == dia.clave }?.meta ?? vecesAlDia
    }

    /// Los días hechos de esa semana, de lunes a domingo. Con `antes`, solo los anteriores a ese día.
    func hechas(enLaSemanaDe dia: Dia, antes: Bool = false) -> Int {
        let lunes = dia.lunes.clave, fin = antes ? dia.clave : dia.lunes.sumando(7).clave
        return Set(marcas.lazy.filter { $0.completa && $0.dia >= lunes && $0.dia < fin }.map(\.dia)).count
    }

    /// Si ese día ya había algo que contar de ella.
    func existia(antesDe dia: Dia) -> Bool {
        creadaEl < dia.clave || marcas.contains { $0.dia < dia.clave }
    }

    /// Los últimos siete días, para las barritas de la fila.
    func semana(hasta dia: Dia) -> [Huella] {
        let porDia = Dictionary(marcas.map { ($0.dia, $0.completa) }) { $0 || $1 }
        return dia.ultimosSiete.map { d in
            if let completa = porDia[d.clave] { return completa ? .hecha : .aMedias }
            // Los días libres de «3 veces por semana» no son faltas.
            return toca(d) && (porSemana == nil || d == dia) ? .pendiente : .descanso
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

/// Un día en que se hizo una actividad.
@Model
final class Marca {
    var dia: String
    /// La hora en que se marcó. Sin valor si se corrigió otro día.
    var cuando: Date?
    /// Cuántas veces ese día, de las que se pedían entonces.
    var cuantas: Int = 1
    var meta: Int = 1
    var actividad: Actividad?

    var completa: Bool { cuantas >= meta }

    init(dia: Dia, actividad: Actividad, cuando: Date? = nil, cuantas: Int = 1, meta: Int = 1) {
        self.dia = dia.clave
        self.cuando = cuando
        self.cuantas = cuantas
        self.meta = meta
        self.actividad = actividad
    }
}

enum Frecuencia: Hashable, Sendable {
    case diario
    case algunosDias(Set<DiaDeSemana>)
    case porSemana(Int)
    case soloHoy
}

enum Huella: Sendable {
    case hecha, aMedias, pendiente, descanso
}
