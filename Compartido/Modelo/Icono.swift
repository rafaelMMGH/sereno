import Foundation

/// El dibujo de una actividad. Si no se elige uno, se sugiere por el nombre.
enum Icono: String, CaseIterable, Identifiable, Sendable {
    case cama, ducha, tazon, cepillo, vaso, pan
    case cubiertos, caminar, plato, estirar, telefono, camisa
    case libro, planta, pesas, pastilla, luna, estrella

    var id: String { rawValue }

    var nombre: String {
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
    private static let pistas: [(Icono, [String])] = [
        (.planta, ["plant", "regar", "riego", "jardin", "maceta"]),
        (.cepillo, ["diente", "cepill", "hilo dental"]),
        (.camisa, ["ropa", "vestir", "planchar", "camisa"]),
        (.cama, ["cama ", "tender", "sabana"]),
        (.ducha, ["banar", "bano ", "duch"]),
        (.pastilla, ["pastilla", "medicina", "medicamento", "vitamina"]),
        (.vaso, ["agua ", "vaso", "hidrat"]),
        (.tazon, ["desayun", "cafe ", "avena", "cereal"]),
        (.pan, ["pan ", "compra", "super ", "mandado"]),
        (.cubiertos, ["comer", "comida", "cena ", "cenar", "cocina", "almorzar", "almuerzo"]),
        (.caminar, ["caminar", "caminata", "correr", "pasear", "paseo", "perro"]),
        (.plato, ["plato", "traste", "lavar", "fregar"]),
        (.estirar, ["estirar", "yoga"]),
        (.telefono, ["llamar", "llamada", "telefon"]),
        (.libro, ["leer", "libro", "lectura", "estudi"]),
        (.pesas, ["gym", "gimnasi", "ejercicio", "pesas", "entrenar"]),
        (.luna, ["dormir", "siesta", "medita", "descans"]),
    ]

    static func sugerido(para nombre: String) -> Icono {
        let palabras = nombre
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
            .split { !$0.isLetter && !$0.isNumber }
        let texto = " " + palabras.joined(separator: " ") + " "
        return pistas.first { $0.1.contains { texto.contains(" " + $0) } }?.0 ?? .estrella
    }
}
