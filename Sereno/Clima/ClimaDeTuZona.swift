import Foundation
import Observation

/// El clima de la zona, para el cielo de Hoy. Viene apagado y nunca estorba: sin permiso, sin conexión
/// o sin respuesta, `vigente` es nil y Hoy muestra el dibujo de siempre.
@MainActor @Observable
final class ClimaDeTuZona {
    static let comun = ClimaDeTuZona(ubicacion: Ubicacion(), bajar: OpenMeteo.bajar, guardado: .standard)

    static let clave = "climaDeTuZona"
    /// Se pregunta cuando mucho cada media hora, y después de dos horas ya no se le cree.
    static let cadaCuanto: TimeInterval = 30 * 60, vigencia: TimeInterval = 2 * 3600

    /// Lo último que se supo. Del lugar no se guarda nada.
    private struct Lectura: Codable {
        var clima: Clima
        var fecha: Date

        func tiene(menosDe segundos: TimeInterval, _ ahora: Date) -> Bool { abs(ahora.timeIntervalSince(fecha)) < segundos }
    }

    private(set) var prendido: Bool
    private(set) var permiso = PermisoDeUbicacion.falta
    private var lectura: Lectura? {
        didSet { guardado.set(try? lectura.map(JSONEncoder().encode), forKey: Self.clave + ".lectura") }
    }

    @ObservationIgnored private(set) var buscando = false
    /// El iPhone está preguntando si se da permiso.
    @ObservationIgnored private var preguntando = false
    @ObservationIgnored private let ubicacion: any Ubicar
    @ObservationIgnored private let bajar: @Sendable (URL) async throws -> Data
    @ObservationIgnored private let guardado: UserDefaults
    @ObservationIgnored private let reloj: () -> Date

    init(
        ubicacion: any Ubicar, bajar: @escaping @Sendable (URL) async throws -> Data, guardado: UserDefaults,
        reloj: @escaping () -> Date = { .now }
    ) {
        self.ubicacion = ubicacion
        self.bajar = bajar
        self.guardado = guardado
        self.reloj = reloj
        prendido = guardado.bool(forKey: Self.clave)
        lectura = guardado.data(forKey: Self.clave + ".lectura").flatMap { try? JSONDecoder().decode(Lectura.self, from: $0) }
        ubicacion.alCambiar = { [weak self] in self?.cambio(a: $0) }
        if prendido { ubicacion.empezar() }
    }

    /// El clima que se puede mostrar, si se sabe. Al abrir se ve el último, sin esperar a saber si aún hay permiso.
    var vigente: Clima? { prendido && permiso != .no ? lectura?.clima : nil }

    /// La ubicación se pide hasta que alguien lo prende.
    func prender(_ si: Bool) {
        prendido = si
        guardado.set(si, forKey: Self.clave)
        guard si else { lectura = nil; return }
        if permiso == .falta {
            preguntando = true
            ubicacion.empezar()
            ubicacion.pedirPermiso()
        } else {
            Task { await ponerAlDia() }
        }
    }

    private func cambio(a nuevo: PermisoDeUbicacion) {
        permiso = nuevo
        if nuevo == .falta {
            // Se había permitido «una vez». Volver a preguntar sin que nadie lo pida sería molesto: se apaga.
            if !preguntando { prender(false) }
        } else {
            preguntando = false
            Task { await ponerAlDia() }
        }
    }

    /// Pregunta si ya toca. De noche no hace falta: se ve la luna.
    func ponerAlDia() async {
        let ahora = reloj()
        if let lectura, !lectura.tiene(menosDe: Self.vigencia, ahora) { self.lectura = nil }
        guard prendido, permiso == .si, !buscando, Momento.actual(ahora) != .noche,
              lectura?.tiene(menosDe: Self.cadaCuanto, ahora) != true
        else { return }
        buscando = true
        defer { buscando = false }
        guard let clima = try? await OpenMeteo.leer(bajar(OpenMeteo.consulta(ubicacion.lugar()))), prendido else { return }
        lectura = Lectura(clima: clima, fecha: ahora)
    }
}
