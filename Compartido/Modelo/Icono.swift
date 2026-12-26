import Foundation

/// El dibujo de una actividad. Si no se elige uno, se sugiere por el nombre.
enum Icono: String, CaseIterable, Identifiable, Sendable {
    case cama, ducha, tazon, cepillo, vaso, pan
    case cubiertos, caminar, plato, estirar, telefono, camisa
    case libro, planta, pesas, pastilla, luna, estrella

    var id: String { rawValue }

    var nombre: String { String(localized: texto) }

    private var texto: String.LocalizationValue {
        switch self {
        case .cama: "Cama"
        case .ducha: "Ducha"
        case .tazon: "Tazón"
        case .cepillo: "Cepillo de dientes"
        case .vaso: "Vaso"
        case .pan: "Pan"
        case .cubiertos: "Cubiertos"
        case .caminar: "Caminar"
        case .plato: "Plato"
        case .estirar: "Estirarse"
        case .telefono: "Teléfono"
        case .camisa: "Ropa"
        case .libro: "Libro"
        case .planta: "Planta"
        case .pesas: "Pesas"
        case .pastilla: "Pastilla"
        case .luna: "Luna"
        case .estrella: "Estrella"
        }
    }

    /// Comienzos de palabra que llevan a cada icono; con un espacio al final, la palabra completa.
    /// Gana la primera que aparezca, así que lo más concreto va antes («lavar la ropa» no es de platos).
    /// Van los dos idiomas juntos: se escribe «gym» en español y también se cambia el idioma del iPhone.
    private static let pistas: [(Icono, [String])] = [
        (.planta, ["plant", "regar", "riego", "jardin", "maceta", "garden"]),
        (.cepillo, ["diente", "cepill", "hilo dental", "teeth", "tooth", "brush", "floss"]),
        (.camisa, ["ropa", "vestir", "planchar", "camisa", "cloth", "laundry", "dress", "outfit", "iron "]),
        // «Go to bed» es dormir; «make the bed» es de cama.
        (.luna, ["go to bed ", "bedtime"]),
        (.cama, ["cama ", "tender", "sabana", "bed "]),
        (.ducha, ["banar", "bano ", "duch", "shower", "bath "]),
        (.pastilla, ["pastilla", "medic", "vitamin", "pill ", "pills "]),
        (.vaso, ["agua ", "vaso", "hidrat", "water ", "hydrat"]),
        (.tazon, ["desayun", "cafe ", "avena", "cereal", "breakfast", "coffee", "tea ", "oat"]),
        (.pan, ["pan ", "compra", "super ", "mandado", "bread", "grocer", "shopping"]),
        (.cubiertos, ["comer", "comida", "cena ", "cenar", "cocina", "almorzar", "almuerzo", "lunch", "dinner", "supper", "cook", "meal", "eat "]),
        (.caminar, ["caminar", "caminata", "correr", "pasear", "paseo", "perro", "walk", "run ", "running", "jog", "dog "]),
        (.plato, ["plato", "traste", "lavar", "fregar", "dish"]),
        (.estirar, ["estirar", "yoga", "stretch"]),
        (.telefono, ["llamar", "llamada", "telefon", "call ", "phone"]),
        (.libro, ["leer", "libro", "lectura", "estudi", "read ", "reading", "book", "study"]),
        (.pesas, ["gym", "gimnasi", "ejercicio", "pesas", "entrenar", "workout", "work out ", "exercise", "weights"]),
        (.luna, ["dormir", "siesta", "medita", "descans", "sleep", "nap ", "rest "]),
    ]

    static func sugerido(para nombre: String) -> Icono {
        let palabras = nombre
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
            .split { !$0.isLetter && !$0.isNumber }
        let texto = " " + palabras.joined(separator: " ") + " "
        return pistas.first { $0.1.contains { texto.contains(" " + $0) } }?.0 ?? .estrella
    }
}
