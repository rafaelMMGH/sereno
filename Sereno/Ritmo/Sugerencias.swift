import Foundation
import Observation

/// Cuál idea se enseña y qué se respondió. Una a la vez, y nunca más de una por semana.
@MainActor @Observable
final class Sugerencias {
    static let comun = Sugerencias()

    /// Lo último que se respondió: sigue a la vista ese día, por si se quiere deshacer.
    struct Respuesta {
        let idea: Idea
        let aceptada: Bool
        let dia: Dia
        /// Cómo estaban y cómo quedaron las actividades.
        fileprivate let antes: [UUID: Forma]
        fileprivate let despues: [UUID: Forma]
        fileprivate let previo: Guardado
        /// Las veces que iban hoy: al pedir menos, las que sobran se recortan.
        fileprivate var ibanHoy = 0
    }

    fileprivate struct Guardado: Codable, Equatable {
        var prendidas = true
        /// Las que se dejaron como estaban, que no vuelven a salir.
        var rechazadas: Set<String> = []
        /// Cuándo se respondió la última.
        var ultima: String?
        /// Cuándo se ofreció empezar algo nuevo por última vez.
        var nueva: String?
    }

    private(set) var respuesta: Respuesta?
    /// Se apagaron desde una idea: ahí mismo se pueden volver a prender.
    private(set) var recienApagadas = false
    private var guardado: Guardado {
        didSet { lugar?.set(try? JSONEncoder().encode(guardado), forKey: Self.clave) }
    }
    @ObservationIgnored private let lugar: UserDefaults?

    private static let clave = "sugerencias"
    static let descanso = 7
    static let descansoDeNueva = 56

    /// Sin lugar donde guardar, se olvida al cerrar: así van los ejemplos y las pruebas.
    init(lugar: UserDefaults?) {
        self.lugar = lugar
        guardado = lugar?.data(forKey: Self.clave).flatMap { try? JSONDecoder().decode(Guardado.self, from: $0) } ?? Guardado()
    }

    private convenience init() {
        var lugar: UserDefaults? = .standard
        #if DEBUG
        // Lo que se responda en los ejemplos no debe cambiar lo de verdad.
        let proceso = ProcessInfo.processInfo
        if proceso.arguments.contains("-demostracion") || proceso.environment["XCTestConfigurationFilePath"] != nil { lugar = nil }
        #endif
        self.init(lugar: lugar)
    }

    var prendidas: Bool {
        get { guardado.prendidas }
        set {
            recienApagadas = false
            guardado.prendidas = newValue
        }
    }

    /// La que toca enseñar.
    func siguiente(_ actividades: [Actividad], hoy: Dia) -> Idea? {
        guard prendidas, pasaron(Self.descanso, desde: guardado.ultima, hoy) else { return nil }
        let conNueva = pasaron(Self.descansoDeNueva, desde: guardado.nueva, hoy)
        return BuscadorDeIdeas(actividades, hoy: hoy).primera {
            !guardado.rechazadas.contains($0.id) && ($0.clase != .nueva || conNueva)
        }
    }

    private func pasaron(_ dias: Int, desde: String?, _ hoy: Dia) -> Bool {
        desde.map { Dia(clave: $0).sumando(dias) <= hoy } ?? true
    }

    /// Hace el cambio y deja a la vista cómo deshacerlo.
    func aceptar(_ idea: Idea, _ diario: Diario, _ actividades: [Actividad], hoy: Dia) throws {
        let antes = try diario.formas()
        let ibanHoy = actividades.first { $0.id == idea.actividad }?.cuenta(hoy) ?? 0
        try diario.aplicar(idea, actividades, hoy: hoy)
        // Empezar algo nuevo abre el formulario: aquí no hay nada que deshacer.
        let queda = idea.clase == .nueva ? nil : Respuesta(
            idea: idea, aceptada: true, dia: hoy, antes: antes, despues: try diario.formas(), previo: guardado, ibanHoy: ibanHoy
        )
        anotar(idea, hoy)
        respuesta = queda
    }

    /// La deja como está y no la vuelve a proponer.
    func rechazar(_ idea: Idea, hoy: Dia) {
        let queda = Respuesta(idea: idea, aceptada: false, dia: hoy, antes: [:], despues: [:], previo: guardado)
        guardado.rechazadas.insert(idea.id)
        anotar(idea, hoy)
        respuesta = queda
    }

    private func anotar(_ idea: Idea, _ hoy: Dia) {
        guardado.ultima = hoy.clave
        if idea.clase == .nueva { guardado.nueva = hoy.clave }
    }

    /// Todo como antes de responder, y la idea otra vez a la vista.
    func deshacer(_ diario: Diario, _ actividades: [Actividad], hoy: Dia) throws {
        guard let respuesta else { return }
        if respuesta.aceptada { try diario.volver(a: respuesta.antes, desde: respuesta.despues, hoy: hoy) }
        if case .veces(let cuantas, _) = respuesta.idea.cambio, respuesta.aceptada, respuesta.ibanHoy > cuantas,
           let actividad = actividades.first(where: { $0.id == respuesta.idea.actividad }), actividad.cuenta(hoy) == cuantas {
            try diario.anotar(actividad, cuantas: respuesta.ibanHoy, en: hoy)
        }
        guardado = respuesta.previo
        self.respuesta = nil
    }

    func apagarDesdeUnaIdea() {
        guardado.prendidas = false
        respuesta = nil
        recienApagadas = true
    }
}

extension Diario {
    /// Lo que cambia con una idea. El historial se queda igual.
    func aplicar(_ idea: Idea, _ actividades: [Actividad], hoy: Dia) throws {
        guard let actividad = actividades.first(where: { $0.id == idea.actividad }) else { return }
        let ancla = actividades.first { $0.id == actividad.despuesDe }
        func cambiar(a momento: Momento?? = nil, porSemana: Int? = nil, veces: Int? = nil, despuesDe: Actividad?) throws {
            try self.cambiar(
                actividad, nombre: actividad.nombre, icono: actividad.iconoElegido,
                momento: momento ?? (actividad.todoElDia ? nil : actividad.momento),
                dias: Set(actividad.dias.compactMap(DiaDeSemana.init)),
                porSemana: porSemana ?? actividad.porSemana, vecesAlDia: veces ?? actividad.vecesAlDia,
                despuesDe: despuesDe, espera: despuesDe?.id == ancla?.id ? actividad.espera : nil, hoy: hoy
            )
        }
        switch idea.cambio {
        case .momento(let otro, _): try cambiar(a: .some(otro), despuesDe: nil)
        case .veces(let cuantas, _): try cambiar(veces: cuantas, despuesDe: ancla)
        case .porSemana(let cuantas, _): try cambiar(porSemana: cuantas, despuesDe: ancla)
        case .despues(let otra, _, _, _, _):
            guard let otra = actividades.first(where: { $0.id == otra }) else { return }
            try cambiar(despuesDe: otra)
        case .pausar: try pausar(actividad, hoy: hoy, vuelve: nil)
        case .nueva: break
        }
    }
}
