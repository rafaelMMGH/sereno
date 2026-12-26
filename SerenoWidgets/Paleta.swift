import SwiftUI
import WidgetKit

/// Los colores de la app. Cuando el iPhone tiñe los widgets o los pone en la pantalla de bloqueo,
/// solo cuenta la opacidad, así que lo hecho y lo pendiente se distinguen por ella.
struct Paleta {
    let tinta, secundario, superficie, vacio, apagado, hecho, sobreHecho: Color

    init(_ modo: WidgetRenderingMode) {
        if modo == .fullColor {
            tinta = Tema.tinta
            secundario = Tema.secundario
            superficie = Self.sobreVidrio(Tema.superficie, 0.1)
            vacio = Self.sobreVidrio(Tema.vacio, 0.18)
            apagado = Tema.apagado
            hecho = Tema.hecho
            sobreHecho = Tema.sobreHecho
        } else {
            tinta = .white
            secundario = .white.opacity(0.75)
            superficie = .white.opacity(0.12)
            vacio = .white.opacity(0.2)
            apagado = .white.opacity(0.35)
            hecho = .white.opacity(modo == .accented ? 0.4 : 1)
            sobreHecho = .white
        }
    }

    /// En oscuro, iOS puede cambiar el fondo por uno translúcido: ahí se aclara lo que haya detrás.
    private static func sobreVidrio(_ claro: Color, _ opacidad: CGFloat) -> Color {
        let claro = UIColor(claro)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: opacidad) : claro.resolvedColor(with: $0) })
    }
}

/// El relleno de los widgets de inicio y su límite de letra: el espacio no crece con ella.
extension View {
    func enWidget() -> some View {
        dynamicTypeSize(...DynamicTypeSize.xLarge)
            .containerBackground(for: .widget) { Tema.fondo }
    }
}
