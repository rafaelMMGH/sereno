import SwiftUI

/// Los colores de la app: los mismos en todas las pantallas. Solo cambian entre claro y oscuro.
enum Tema {
    static let fondo = Color(claro: 0xFFFFFF, oscuro: 0x141829)
    static let superficie = Color(claro: 0xF0F2EF, oscuro: 0x232A44)
    static let tinta = Color(claro: 0x161A2B, oscuro: 0xEEF1F8)
    static let secundario = Color(claro: 0x5A605C, oscuro: 0xA9B1CA)
    /// Solo para texto grande y bordes: los momentos que no están elegidos.
    static let apagado = Color(claro: 0x868C88, oscuro: 0x6F799A)
    /// Lo que aún no se llena: cuadros y etapas vacíos.
    static let vacio = Color(claro: 0xDDE1DD, oscuro: 0x2B3352)
    static let fondoDePila = Color(claro: 0xE4E7E8, oscuro: 0x343C5A)
    /// Un panel encima de `fondoDePila`.
    static let panel = Color(claro: 0xFFFFFF, oscuro: 0x232A44)
    static let hecho = Color(claro: 0x2F6BFF, oscuro: 0x2F6BFF)
    static let sobreHecho = Color.white
    /// El azul para texto, que se lee bien sobre el fondo.
    static let enlace = Color(claro: 0x2459D9, oscuro: 0x8FB0FF)
    /// El margen del sistema: así el contenido queda en línea con las barras.
    static let margen: CGFloat = 16
    /// Solo para borrar.
    static let peligro = Color(claro: 0xB42318, oscuro: 0xFF8A80)
}

extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }

    init(claro: UInt32, oscuro: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: oscuro) : UIColor(hex: claro) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255,
            green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
