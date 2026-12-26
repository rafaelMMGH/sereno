import Foundation

/// El idioma en que habla la app: el del iPhone, si es uno de estos.
enum Idioma: String, Sendable {
    case espanol = "es", ingles = "en"

    static let actual = Bundle.main.preferredLocalizations.first.flatMap { Idioma(rawValue: String($0.prefix(2))) } ?? .espanol
}

extension Locale {
    /// Con el que se escriben las fechas y las listas que van dentro de una frase: el de la frase, no el de la región.
    static let sereno: Locale = switch Idioma.actual {
    case .espanol: Locale(identifier: "es_MX")
    // En inglés, el orden del día y el mes sí depende de la región.
    case .ingles: Locale.current.language.languageCode == .english ? .current : Locale(identifier: "en_US")
    }
}

extension String {
    var conMayuscula: String { prefix(1).uppercased() + dropFirst() }
    var conMinuscula: String { prefix(1).lowercased() + dropFirst() }

    /// Una actividad a media frase: «después de lavarme los dientes». En inglés va entre comillas y tal como se escribió.
    var enFrase: String { Idioma.actual == .espanol ? conMinuscula : self }
}

extension Sequence<String> {
    /// «lunes, martes y jueves»
    var enLista: String { Array(self).formatted(.list(type: .and).locale(.sereno)) }
}
