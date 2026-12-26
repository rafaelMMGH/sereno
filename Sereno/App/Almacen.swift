import SwiftData
import SwiftUI

/// Los datos que usa la app. Si un widget marcó algo mientras no se veía, los vuelve a abrir:
/// un contexto que ya está abierto no se entera de lo que escribe otro proceso.
@MainActor @Observable
final class Almacen {
    static let comun = Almacen()

    private(set) var contenedor: ModelContainer
    /// Solo la ve quien abre la app por primera vez, sin datos.
    private(set) var faltaBienvenida = false
    /// Los datos están, pero no se pudieron abrir. Mientras tanto, `contenedor` está vacío y no guarda nada.
    private(set) var noAbre = false
    /// Sigue vivo mientras las pantallas pasan al nuevo.
    @ObservationIgnored private var previo: ModelContainer?
    @ObservationIgnored private var vistos = CambiosDeWidget.cuantos
    @ObservationIgnored private let guarda: Bool

    private static let vista = "bienvenidaVista"

    private init() {
        #if DEBUG
        // Con «-demostracion» la app abre con historial de ejemplo, con «-bienvenida» como si fuera la primera vez
        // y con «-rescate» como si no se pudieran abrir los datos. Ni eso ni las pruebas tocan los datos reales.
        let proceso = ProcessInfo.processInfo
        let primeraVez = proceso.arguments.contains("-bienvenida")
        let rescate = proceso.arguments.contains("-rescate")
        if primeraVez || rescate || proceso.arguments.contains("-demostracion") || proceso.environment["XCTestConfigurationFilePath"] != nil {
            contenedor = primeraVez || rescate ? Deposito.enMemoria() : (try? Demostracion.contenedor()) ?? Deposito.enMemoria()
            faltaBienvenida = primeraVez
            noAbre = rescate
            guarda = false
            AjustesDeAvisos.deEjemplo = true
            Agenda.activa = false
            return
        }
        #endif
        guarda = true
        contenedor = Deposito.enMemoria()
        abrir()
    }

    private func abrir() {
        guard let abierto = try? Deposito.abrir(), let cuantas = try? abierto.mainContext.fetchCount(FetchDescriptor<Actividad>()) else {
            noAbre = true
            // Sin saber qué hay, los avisos que ya estaban puestos se quedan como están.
            Agenda.activa = false
            return
        }
        previo = contenedor
        contenedor = abierto
        noAbre = false
        Agenda.activa = true
        faltaBienvenida = cuantas == 0 && !UserDefaults.standard.bool(forKey: Self.vista)
        guard cuantas > 0 else { return }
        // Quien ya la usaba no la verá aunque un día quite todo.
        UserDefaults.standard.set(true, forKey: Self.vista)
        let datos = Deposito.enUso, hoy = Dia.hoy()
        Task.detached(priority: .utility) { try? Deposito.copias.guardar(datos, hoy: hoy) }
    }

    func terminarBienvenida() {
        faltaBienvenida = false
        if guarda { UserDefaults.standard.set(true, forKey: Self.vista) }
    }

    func ponerAlDia() {
        guard guarda else { return }
        // Recién encendido el iPhone, los datos no se pueden leer hasta que se desbloquea.
        if noAbre { return abrir() }
        let cambios = CambiosDeWidget.cuantos
        guard cambios != vistos, let nuevo = try? Deposito.abrir() else { return }
        vistos = cambios
        previo = contenedor
        contenedor = nuevo
    }

    // MARK: Rescate

    var ultimaCopia: Copia? {
        #if DEBUG
        if !guarda { return Copia(dia: .hoy().sumando(-1), archivo: Deposito.enUso) }
        #endif
        return Deposito.copias.todas.first
    }

    /// Dice si se pudo.
    func reintentar() -> Bool {
        if guarda { abrir() }
        return !noAbre
    }

    /// Dice si se pudo.
    func usar(_ copia: Copia) -> Bool {
        guard guarda, (try? Deposito.copias.reponer(copia, en: Deposito.enUso)) != nil else { return false }
        return reintentar()
    }
}
