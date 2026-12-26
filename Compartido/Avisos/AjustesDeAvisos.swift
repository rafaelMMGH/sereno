import Foundation

/// Qué avisos quiere la persona. Viven donde también los leen los widgets y el aviso abierto,
/// porque marcar algo desde ahí cambia lo que hay que avisar.
struct AjustesDeAvisos: Codable, Equatable, Sendable {
    struct Hora: Codable, Hashable, Sendable {
        var hora: Int
        var minuto = 0
    }

    var prendidos: Set<Momento> = []
    var horas: [Momento: Hora] = [.manana: Hora(hora: 9), .tarde: Hora(hora: 16), .noche: Hora(hora: 21)]
    var soloSiFalta = true
    /// El día en que se pidió «Hoy ya no avisar».
    var silenciado: String?
    /// Sin valor en lo guardado antes de que existiera: así esos ajustes se siguen pudiendo leer.
    private var delResumen: Resumen?

    /// El del resumen de la semana, que viene apagado.
    struct Resumen: Codable, Hashable, Sendable {
        var prendido = false
        var dia = DiaDeSemana.domingo
        var hora = Hora(hora: 20)
    }

    var resumen: Resumen {
        get { delResumen ?? Resumen() }
        set { delResumen = newValue }
    }

    func hora(_ momento: Momento) -> Hora { horas[momento] ?? Hora(hora: 9) }

    private static let clave = "avisos"
    /// Los datos de ejemplo no deben cambiar los avisos de verdad.
    @MainActor static var deEjemplo = false {
        didSet { UserDefaults(suiteName: lugar)?.removeObject(forKey: clave) }
    }

    @MainActor private static var lugar: String { deEjemplo ? "app.sereno.demostracion" : Deposito.grupo }

    @MainActor static var guardados: AjustesDeAvisos {
        get {
            UserDefaults(suiteName: lugar)?.data(forKey: clave)
                .flatMap { try? JSONDecoder().decode(AjustesDeAvisos.self, from: $0) } ?? AjustesDeAvisos()
        }
        set { UserDefaults(suiteName: lugar)?.set(try? JSONEncoder().encode(newValue), forKey: clave) }
    }
}
