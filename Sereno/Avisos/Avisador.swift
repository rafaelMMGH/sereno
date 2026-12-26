import Foundation
import Observation
import SwiftData
import UserNotifications

/// Responde cuando se toca un aviso o uno de sus botones.
@MainActor @Observable
final class Avisador: NSObject {
    static let comun = Avisador()

    /// Lo que un aviso pidió abrir.
    var pedido: Enlace?

    private enum Accion { static let abrir = "abrir", silenciar = "silenciar", hecha = "hecha" }

    func preparar() {
        let centro = UNUserNotificationCenter.current()
        centro.delegate = self
        func accion(_ id: String, _ titulo: String, _ icono: String, abre: Bool = false) -> UNNotificationAction {
            UNNotificationAction(
                identifier: id, title: titulo, options: abre ? .foreground : [], icon: .init(systemImageName: icono)
            )
        }
        let abrir = accion(Accion.abrir, String(localized: "Abrir Sereno"), "arrow.up.right", abre: true)
        centro.setNotificationCategories([
            UNNotificationCategory(
                identifier: Aviso.Tipo.momento.rawValue,
                actions: [abrir, accion(Accion.silenciar, String(localized: "Hoy ya no avisar"), "bell.slash")], intentIdentifiers: []
            ),
            UNNotificationCategory(
                identifier: Aviso.Tipo.espera.rawValue,
                actions: [accion(Accion.hecha, String(localized: "Marcar como hecho"), "checkmark"), abrir], intentIdentifiers: []
            ),
            UNNotificationCategory(identifier: Aviso.Tipo.semana.rawValue, actions: [abrir], intentIdentifiers: []),
        ])
    }

    private func responder(_ accion: String, _ datos: [String: String]) async {
        let almacen = Almacen.comun
        almacen.ponerAlDia()
        let contexto = almacen.contenedor.mainContext
        switch accion {
        case Accion.silenciar:
            AjustesDeAvisos.guardados.silenciado = datos[Aviso.Dato.dia]
            Agenda.ponerAlDia(contexto)
        case Accion.hecha:
            guard let dia = datos[Aviso.Dato.dia], let id = datos[Aviso.Dato.actividad] else { return }
            let todas = (try? contexto.fetch(FetchDescriptor<Actividad>())) ?? []
            if let actividad = todas.first(where: { $0.id.uuidString == id }) {
                try? Diario(contexto: contexto).avanzar(actividad, true, en: Dia(clave: dia))
            }
        case UNNotificationDismissActionIdentifier:
            return
        default:
            pedido = datos[Aviso.Dato.semana].map { .semana(Dia(clave: $0)) } ?? datos[Aviso.Dato.momento].flatMap(Momento.init).map(Enlace.momento)
        }
        await Agenda.terminar()
    }
}

extension Avisador: UNUserNotificationCenterDelegate {
    /// Con la app abierta, lo del momento ya está a la vista.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let esDelMomento = notification.request.content.categoryIdentifier == Aviso.Tipo.momento.rawValue
        completionHandler(esDelMomento ? [] : [.banner, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let accion = response.actionIdentifier
        var datos: [String: String] = [:]
        for (clave, valor) in response.notification.request.content.userInfo {
            if let clave = clave as? String, let valor = valor as? String { datos[clave] = valor }
        }
        nonisolated(unsafe) let terminar = completionHandler
        Task { @MainActor in
            await responder(accion, datos)
            terminar()
        }
    }
}
