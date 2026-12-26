import Observation
import UserNotifications

/// Si el iPhone deja avisar a Sereno.
@MainActor @Observable
final class PermisoDeAvisos {
    enum Estado { case falta, si, no }

    static let comun = PermisoDeAvisos()

    private(set) var estado = Estado.falta

    func leer() async {
        estado = switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .falta
        case .denied: .no
        default: .si
        }
    }

    /// El iPhone pregunta una sola vez; después solo se cambia en Ajustes.
    func pedir() async -> Bool {
        await leer()
        if estado == .falta {
            // Sin sonido ni globo: solo se pide mostrar.
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
            await leer()
        }
        return estado == .si
    }
}
