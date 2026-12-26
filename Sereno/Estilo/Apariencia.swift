import SwiftUI

/// El tema de la app: claro, oscuro o el que tenga el iPhone. La app recuerda el que se elija.
/// Los widgets y los avisos viven fuera de la app y siguen siempre al iPhone.
enum Apariencia: String, CaseIterable, Identifiable {
    case claro, oscuro, sistema

    static let clave = "apariencia"

    var id: Self { self }
    var nombre: String { String(localized: texto) }

    private var texto: String.LocalizationValue {
        switch self {
        case .claro: "Claro"
        case .oscuro: "Oscuro"
        case .sistema: "Sistema"
        }
    }
    var estilo: UIUserInterfaceStyle {
        switch self {
        case .claro: .light
        case .oscuro: .dark
        case .sistema: .unspecified
        }
    }
}

extension View {
    /// Pone el tema elegido en toda la ventana, para que también cambien las hojas, los paneles y las alertas.
    func conApariencia() -> some View { modifier(ConApariencia()) }
}

private struct ConApariencia: ViewModifier {
    @AppStorage(Apariencia.clave) private var apariencia = Apariencia.sistema

    func body(content: Content) -> some View {
        content.background { EnLaVentana(estilo: apariencia.estilo).accessibilityHidden(true) }
    }
}

private struct EnLaVentana: UIViewRepresentable {
    let estilo: UIUserInterfaceStyle

    func makeUIView(context: Context) -> Vista {
        let vista = Vista()
        vista.isUserInteractionEnabled = false
        vista.estilo = estilo
        return vista
    }

    func updateUIView(_ vista: Vista, context: Context) { vista.estilo = estilo }

    final class Vista: UIView {
        var estilo = UIUserInterfaceStyle.unspecified {
            didSet { if estilo != oldValue { window?.overrideUserInterfaceStyle = estilo } }
        }

        /// Antes del primer dibujo, para que la app no abra con otro tema.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            window?.overrideUserInterfaceStyle = estilo
        }
    }
}
