import Foundation
import SwiftData
import UserNotifications

/// Le entrega el plan al iPhone. La usan la app, los widgets y el aviso abierto: quien guarda, la pone al día.
@MainActor
enum Agenda {
    /// Con datos de ejemplo no se programa nada.
    static var activa = true
    /// El aviso abierto no debe quitarse a sí mismo mientras se mira.
    static var retiraLosViejos = true

    private static var siguiente: PlanDeAvisos?
    private static var tarea: Task<Void, Never>?

    static func ponerAlDia(_ contexto: ModelContext) {
        guard activa, let actividades = try? contexto.fetch(FetchDescriptor<Actividad>()) else { return }
        siguiente = PlanDeAvisos(actividades, ajustes: .guardados, ahora: .now)
        // De uno en uno: si se marca rápido, solo cuenta el último plan.
        guard tarea == nil else { return }
        tarea = Task {
            while let plan = siguiente {
                siguiente = nil
                await aplicar(plan)
            }
            tarea = nil
        }
    }

    /// Fuera de la app hay que esperar: el sistema detiene el proceso en cuanto termina de responder.
    static func terminar() async { await tarea?.value }

    private static func aplicar(_ plan: PlanDeAvisos) async {
        let centro = UNUserNotificationCenter.current()
        let puestos = Dictionary(await centro.pendingNotificationRequests().map { ($0.identifier, huella($0)) }) { a, _ in a }
        let nuevos = Set(plan.avisos.map(\.id))
        centro.removePendingNotificationRequests(withIdentifiers: puestos.keys.filter { !nuevos.contains($0) })
        for aviso in plan.avisos {
            let pedido = pedido(aviso)
            if puestos[aviso.id] != huella(pedido) { try? await centro.add(pedido) }
        }
        guard retiraLosViejos else { return }
        let viejos = await centro.deliveredNotifications().map(\.request.identifier).filter { !plan.vigentes.contains($0) }
        centro.removeDeliveredNotifications(withIdentifiers: viejos)
    }

    private static func pedido(_ aviso: Aviso) -> UNNotificationRequest {
        let contenido = UNMutableNotificationContent()
        contenido.title = aviso.titulo
        contenido.body = aviso.texto
        contenido.categoryIdentifier = aviso.tipo.rawValue
        contenido.threadIdentifier = aviso.tipo.rawValue
        contenido.userInfo = aviso.datos
        // Sin sonido ni globo: se ve y ya.
        let partes = Calendar.sereno.dateComponents([.year, .month, .day, .hour, .minute, .second], from: aviso.fecha)
        return UNNotificationRequest(
            identifier: aviso.id, content: contenido,
            trigger: UNCalendarNotificationTrigger(dateMatching: partes, repeats: false)
        )
    }

    private static func huella(_ pedido: UNNotificationRequest) -> [String] {
        let partes = (pedido.trigger as? UNCalendarNotificationTrigger)?.dateComponents
        let cuando = [partes?.day, partes?.hour, partes?.minute, partes?.second].map { "\($0 ?? -1)" }
        return [pedido.content.title, pedido.content.body] + cuando
    }
}
