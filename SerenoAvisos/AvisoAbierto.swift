import SwiftData
import SwiftUI
import UserNotifications
import UserNotificationsUI

/// El aviso de un momento al mantenerlo pulsado: lo que falta, para marcarlo ahí mismo.
final class AvisoAbierto: UIViewController, UNNotificationContentExtension {
    private var contenedor: ModelContainer?

    func didReceive(_ notification: UNNotification) {
        let datos = notification.request.content.userInfo
        guard contenedor == nil,
              let dia = (datos[Aviso.Dato.dia] as? String).map(Dia.init(clave:)),
              let momento = (datos[Aviso.Dato.momento] as? String).flatMap(Momento.init),
              let abierto = try? Deposito.abrirSiExiste(),
              let actividades = try? abierto.mainContext.fetch(FetchDescriptor<Actividad>())
        else { return }
        contenedor = abierto
        Agenda.retiraLosViejos = false
        let faltan = Lista(actividades, momento: momento, dia: dia).todas.filter { $0.momento == momento && !$0.hecha(dia) }
        let vista = UIHostingController(rootView: LoQueFalta(
            titulo: notification.request.content.title, actividades: faltan, dia: dia,
            diario: Diario(contexto: abierto.mainContext)
        ))
        vista.view.backgroundColor = .clear
        view.backgroundColor = UIColor(Tema.fondo)
        vista.sizingOptions = .preferredContentSize
        addChild(vista)
        vista.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(vista.view)
        NSLayoutConstraint.activate([
            vista.view.topAnchor.constraint(equalTo: view.topAnchor),
            vista.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            vista.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        vista.didMove(toParent: self)
        let ancho = view.bounds.width > 0 ? view.bounds.width : 360
        preferredContentSize = vista.sizeThatFits(in: CGSize(width: ancho, height: .greatestFiniteMagnitude))
    }

    override func preferredContentSizeDidChange(forChildContentContainer container: any UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        if container.preferredContentSize.height > 0 { preferredContentSize = container.preferredContentSize }
    }
}

private struct LoQueFalta: View {
    let titulo: String
    /// Las que faltaban al abrirlo: las que se marcan se quedan, por si fue sin querer.
    let actividades: [Actividad]
    let dia: Dia
    let diario: Diario

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(titulo).texto(17, .semibold).accessibilityAddTraits(.isHeader)
                Text(Lista.estado(faltan: actividades.count { !$0.hecha(dia) }))
                    .texto(15)
                    .foregroundStyle(Tema.secundario)
            }
            VStack(spacing: 8) {
                ForEach(actividades) { fila($0) }
            }
        }
        .foregroundStyle(Tema.tinta)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func fila(_ actividad: Actividad) -> some View {
        let hecha = actividad.hecha(dia)
        return Button {
            guard (try? diario.alternar(actividad, en: dia)) != nil else { return }
            CambiosDeWidget.anotar()
        } label: {
            HStack(spacing: 12) {
                DibujoDeIcono(actividad.icono, 28)
                Text(actividad.nombre).texto(17, .medium).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if actividad.meta(dia) > 1, !hecha {
                    Text("\(actividad.cuenta(dia)) de \(actividad.meta(dia))").texto(15).foregroundStyle(Tema.secundario)
                }
                Check(20).opacity(hecha ? 1 : 0)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(minHeight: 56)
            .foregroundStyle(hecha ? Tema.sobreHecho : Tema.tinta)
            .background(hecha ? Tema.hecho : Tema.superficie, in: .rect(cornerRadius: 22))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.smooth(duration: 0.25), value: hecha)
        .sensoryFeedback(.impact(weight: .light), trigger: hecha)
        .accessibilityAddTraits(hecha ? .isSelected : [])
    }
}
