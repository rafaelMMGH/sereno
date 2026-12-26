import Foundation

enum Momento: String, CaseIterable, Codable, Identifiable, Sendable {
    case manana, tarde, noche

    var id: String { rawValue }

    var nombre: String { String(localized: texto) }

    private var texto: String.LocalizationValue {
        switch self {
        case .manana: "Mañana"
        case .tarde: "Tarde"
        case .noche: "Noche"
        }
    }

    /// El momento con el que abre la app según la hora.
    static func actual(_ ahora: Date = .now, calendario: Calendar = .sereno) -> Momento {
        switch calendario.component(.hour, from: ahora) {
        case Dia.horaDeInicio..<12: .manana
        case 12..<19: .tarde
        default: .noche
        }
    }
}
