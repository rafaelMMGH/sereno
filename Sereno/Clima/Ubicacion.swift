import CoreLocation

struct Lugar: Equatable, Sendable {
    var latitud: Double
    var longitud: Double
}

enum PermisoDeUbicacion { case falta, si, no }

/// Quien sabe dónde está el teléfono.
@MainActor
protocol Ubicar: AnyObject {
    /// Avisa qué permiso hay: al empezar, y cuando la persona lo da o lo quita.
    var alCambiar: ((PermisoDeUbicacion) -> Void)? { get set }
    func empezar()
    func pedirPermiso()
    func lugar() async throws -> Lugar
}

/// La ubicación del iPhone, siempre aproximada: así se pide en Info.plist.
@MainActor
final class Ubicacion: NSObject, Ubicar, CLLocationManagerDelegate {
    /// No existe hasta que hace falta: con el clima apagado, la app nunca toca la ubicación.
    private lazy var sistema = CLLocationManager()
    private var esperan: [CheckedContinuation<Lugar, any Error>] = []
    var alCambiar: ((PermisoDeUbicacion) -> Void)?

    func empezar() {
        guard sistema.delegate == nil else { return }
        sistema.desiredAccuracy = kCLLocationAccuracyReduced
        // En cuanto lo tiene, avisa qué permiso hay. Preguntárselo aquí detendría la pantalla.
        sistema.delegate = self
    }

    /// El iPhone pregunta una sola vez; después solo se cambia en Ajustes.
    func pedirPermiso() { sistema.requestWhenInUseAuthorization() }

    func lugar() async throws -> Lugar {
        // Para saber el clima sirve dónde estaba hace un rato.
        if let ultimo = sistema.location, ultimo.timestamp.timeIntervalSinceNow > -30 * 60 { return Lugar(ultimo) }
        return try await withCheckedThrowingContinuation {
            esperan.append($0)
            sistema.requestLocation()
        }
    }

    private func contestar(_ resultado: Result<Lugar, any Error>) {
        for espera in esperan { espera.resume(with: resultado) }
        esperan = []
    }

    // El sistema avisa en el hilo donde se creó: el principal.
    nonisolated func locationManager(_ sistema: CLLocationManager, didUpdateLocations lugares: [CLLocation]) {
        guard let lugar = lugares.last.map(Lugar.init) else { return }
        MainActor.assumeIsolated { contestar(.success(lugar)) }
    }

    nonisolated func locationManager(_ sistema: CLLocationManager, didFailWithError error: any Error) {
        MainActor.assumeIsolated { contestar(.failure(error)) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ sistema: CLLocationManager) {
        let permiso: PermisoDeUbicacion = switch sistema.authorizationStatus {
        case .notDetermined: .falta
        case .authorizedWhenInUse, .authorizedAlways: .si
        default: .no
        }
        MainActor.assumeIsolated { alCambiar?(permiso) }
    }
}

private extension Lugar {
    init(_ punto: CLLocation) { self.init(latitud: punto.coordinate.latitude, longitud: punto.coordinate.longitude) }
}
