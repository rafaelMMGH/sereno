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
    /// Sigue vivo mientras las pantallas pasan al nuevo.
    @ObservationIgnored private var previo: ModelContainer?
    @ObservationIgnored private var vistos = CambiosDeWidget.cuantos
    @ObservationIgnored private let guarda: Bool

    private static let vista = "bienvenidaVista"

    private init() {
        do {
            #if DEBUG
            // Con «-demostracion» la app abre con historial de ejemplo y con «-bienvenida», como si fuera la primera vez.
            // Ni eso ni las pruebas tocan los datos reales.
            let proceso = ProcessInfo.processInfo
            let primeraVez = proceso.arguments.contains("-bienvenida")
            if primeraVez || proceso.arguments.contains("-demostracion") || proceso.environment["XCTestConfigurationFilePath"] != nil {
                contenedor = try primeraVez ? Demostracion.vacio() : Demostracion.contenedor()
                faltaBienvenida = primeraVez
                guarda = false
                AjustesDeAvisos.deEjemplo = true
                Agenda.activa = false
                return
            }
            #endif
            contenedor = try Deposito.abrir()
            guarda = true
            let vacio = try contenedor.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 0
            faltaBienvenida = vacio && !UserDefaults.standard.bool(forKey: Self.vista)
            // Quien ya la usaba no la verá aunque un día quite todo.
            if !vacio { UserDefaults.standard.set(true, forKey: Self.vista) }
        } catch {
            fatalError("No se pudo abrir el diario: \(error)")
        }
    }

    func terminarBienvenida() {
        faltaBienvenida = false
        if guarda { UserDefaults.standard.set(true, forKey: Self.vista) }
    }

    func ponerAlDia() {
        let cambios = CambiosDeWidget.cuantos
        guard guarda, cambios != vistos, let nuevo = try? Deposito.abrir() else { return }
        vistos = cambios
        previo = contenedor
        contenedor = nuevo
    }
}
