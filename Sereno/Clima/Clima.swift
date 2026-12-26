import Foundation

/// Los climas que cambian el cielo de Hoy.
enum Clima: String, CaseIterable, Codable, Sendable {
    case despejado, parcial, nublado, niebla, lluvia, tormenta, nieve

    /// El código del tiempo de la Organización Meteorológica Mundial. Uno desconocido no es ninguno.
    init?(codigo: Int) {
        switch codigo {
        case 0, 1: self = .despejado
        case 2: self = .parcial
        case 3: self = .nublado
        case 45, 48: self = .niebla
        case 51...67, 80...82: self = .lluvia
        case 71...77, 85, 86: self = .nieve
        case 95...99: self = .tormenta
        default: return nil
        }
    }

    var nombre: String { String(localized: texto) }

    private var texto: String.LocalizationValue {
        switch self {
        case .despejado: "Despejado"
        case .parcial: "Parcialmente nublado"
        case .nublado: "Nublado"
        case .niebla: "Niebla"
        case .lluvia: "Lluvia"
        case .tormenta: "Tormenta"
        case .nieve: "Nieve"
        }
    }
}

/// El servicio que dice qué clima hay. No pide clave ni cuenta; es gratis mientras la app no tenga anuncios ni
/// suscripciones, y pide que se le dé crédito con un enlace.
enum OpenMeteo {
    static let sitio = URL(string: "https://open-meteo.com/")!

    /// Solo se le dice la zona, redondeada a unos 11 kilómetros. Puede quedar hasta 90 días en sus registros:
    /// por eso `PrivacyInfo.xcprivacy` declara la ubicación aproximada, sin identidad ni seguimiento.
    static func consulta(_ lugar: Lugar) -> URL {
        var partes = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        partes.queryItems = [
            .init(name: "latitude", value: String(format: "%.1f", lugar.latitud)),
            .init(name: "longitude", value: String(format: "%.1f", lugar.longitud)),
            .init(name: "current", value: "weather_code"),
        ]
        return partes.url!
    }

    static func bajar(_ url: URL) async throws -> Data {
        let ajustes = URLSessionConfiguration.ephemeral
        ajustes.timeoutIntervalForRequest = 10
        let sesion = URLSession(configuration: ajustes)
        defer { sesion.finishTasksAndInvalidate() }
        let (datos, respuesta) = try await sesion.data(from: url)
        guard (respuesta as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return datos
    }

    static func leer(_ datos: Data) throws -> Clima {
        struct Respuesta: Decodable {
            struct Ahora: Decodable { let weather_code: Int }
            let current: Ahora
        }
        let codigo = try JSONDecoder().decode(Respuesta.self, from: datos).current.weather_code
        guard let clima = Clima(codigo: codigo) else { throw URLError(.cannotParseResponse) }
        return clima
    }
}
