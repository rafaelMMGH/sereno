import Foundation

/// El dibujo de una actividad. Si no se elige uno, se sugiere por el nombre.
enum Icono: String, CaseIterable, Identifiable, Sendable {
    case cama, ducha, tazon, cepillo, vaso, pan
    case cubiertos, caminar, plato, estirar, telefono, camisa
    case libro, planta, pesas, pastilla, luna, estrella
    case escoba, basura, lavadora, llaves, jabon, peine, crema, corazon
    case manzana, cafe, olla, bici, balon, nadar, tenis, lapiz
    case musica, pincel, soleado, respirar, huella, sobre, compu, cartera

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
        case .escoba: "Escoba"
        case .basura: "Basura"
        case .lavadora: "Lavadora"
        case .llaves: "Llaves"
        case .jabon: "Jabón"
        case .peine: "Peine"
        case .crema: "Crema"
        case .corazon: "Salud"
        case .manzana: "Fruta"
        case .cafe: "Café"
        case .olla: "Cocinar"
        case .bici: "Bicicleta"
        case .balon: "Balón"
        case .nadar: "Nadar"
        case .tenis: "Tenis"
        case .lapiz: "Escribir"
        case .musica: "Música"
        case .pincel: "Pintar"
        case .soleado: "Sol"
        case .respirar: "Respirar"
        case .huella: "Mascota"
        case .sobre: "Correo"
        case .compu: "Computadora"
        case .cartera: "Cuentas"
        }
    }

    /// Comienzos de palabra que llevan a cada icono; con un espacio al final, la palabra completa.
    /// Gana la primera que aparezca, así que lo más concreto va antes («lavar la ropa» no es de platos).
    /// Van los dos idiomas juntos: se escribe «gym» en español y también se cambia el idioma del iPhone.
    private static let pistas: [(Icono, [String])] = [
        (.crema, ["crema", "protector", "bloqueador", "skincare", "sunscreen", "lotion", "moistur"]),
        (.manzana, ["fruta", "manzana", "fruit", "apple"]),
        // Antes que «dientes» y «cepillar»: «cepillar al perro» y «cepillarme el pelo» son de otra cosa.
        (.peine, ["peinar", "peine", "pelo", "cabello", "hair", "comb "]),
        (.huella, ["mascota", "perro", "perra", "gato", "gata", "dog ", "cat ", "pet ", "pets ", "puppy", "kitten"]),
        (.planta, ["plant", "regar", "riego", "jardin", "maceta", "garden"]),
        (.cepillo, ["diente", "cepill", "hilo dental", "teeth", "tooth", "brush", "floss"]),
        (.lavadora, ["lavadora", "lavar la ropa", "lavar ropa", "washing machine", "laundry", "wash clothes"]),
        (.camisa, ["ropa", "vestir", "planchar", "camisa", "cloth", "dress", "outfit", "iron "]),
        // «Go to bed» es dormir; «make the bed» es de cama.
        (.luna, ["go to bed ", "bedtime"]),
        (.cama, ["cama ", "tender", "sabana", "bed "]),
        (.basura, ["basura", "reciclar", "reciclaje", "trash", "garbage", "recycl"]),
        (.escoba, ["barrer", "trapear", "limpiar", "aspirar", "escoba", "sweep", "clean", "vacuum", "mop "]),
        (.jabon, ["manos", "jabon", "hands", "soap"]),
        (.ducha, ["banar", "bano ", "duch", "shower", "bath "]),
        (.pastilla, ["pastilla", "medic", "vitamin", "pill ", "pills "]),
        (.vaso, ["agua ", "vaso", "hidrat", "water ", "hydrat"]),
        (.tazon, ["desayun", "avena", "cereal", "breakfast", "oat"]),
        (.cafe, ["cafe ", "te ", "infusion", "coffee", "tea "]),
        (.olla, ["cocinar", "cocino", "guisar", "hornear", "cook", "bake", "baking"]),
        (.pan, ["pan ", "compra", "super ", "mandado", "bread", "grocer", "shopping"]),
        (.cubiertos, ["comer", "comida", "cena ", "cenar", "almorzar", "almuerzo", "lunch", "dinner", "supper", "meal", "eat "]),
        (.bici, ["bici", "pedalear", "ciclis", "spinning", "bike", "cycling", "ride "]),
        (.nadar, ["nadar", "natacion", "alberca", "piscina", "swim", "pool "]),
        (.balon, ["futbol", "balon", "basquet", "baloncesto", "voleibol", "soccer", "football", "basketball", "volleyball"]),
        (.caminar, ["caminar", "caminata", "correr", "pasear", "paseo", "walk", "run ", "running", "jog"]),
        (.tenis, ["tenis", "zapato", "sneakers", "shoes"]),
        (.plato, ["plato", "traste", "lavar", "fregar", "dish"]),
        (.estirar, ["estirar", "yoga", "stretch"]),
        (.telefono, ["llamar", "llamada", "telefon", "call ", "phone"]),
        (.sobre, ["correo", "carta ", "email", "mail ", "letter"]),
        (.cartera, ["pagar", "pago", "cuentas", "gastos", "ahorr", "presupuesto", "dinero", "pay ", "bills", "budget", "expenses", "money", "saving"]),
        (.lapiz, ["escribir", "mi diario ", "write", "writing", "journal", "diary"]),
        (.musica, ["musica", "guitarra", "piano", "cantar", "music", "guitar", "sing "]),
        (.pincel, ["pintar", "dibujar", "pintura", "dibujo", "paint", "draw"]),
        (.respirar, ["respir", "medita", "breath"]),
        (.soleado, ["tomar el sol", "tomar sol", "asolear", "sunlight", "sunshine"]),
        (.llaves, ["llaves", "cerrar con llave", "keys ", "lock "]),
        (.corazon, ["corazon", "presion", "medico", "doctor", "salud", "heart", "blood pressure", "health"]),
        (.libro, ["leer", "libro", "lectura", "estudi", "read ", "reading", "book", "study"]),
        (.pesas, ["gym", "gimnasi", "ejercicio", "pesas", "entrenar", "workout", "work out ", "exercise", "weights"]),
        // Después de las pesas, por «work out».
        (.compu, ["computadora", "trabaj", "programar", "comput", "laptop", "work ", "coding"]),
        (.luna, ["dormir", "siesta", "descans", "sleep", "nap ", "rest "]),
    ]

    static func sugerido(para nombre: String) -> Icono {
        let palabras = nombre
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es"))
            .split { !$0.isLetter && !$0.isNumber }
        let texto = " " + palabras.joined(separator: " ") + " "
        return pistas.first { $0.1.contains { texto.contains(" " + $0) } }?.0 ?? .estrella
    }
}

extension Icono {
    /// Los temas en los que se reparten para elegir.
    enum Grupo: CaseIterable, Identifiable {
        case casa, cuidado, comida, movimiento, gustos, pendientes

        var id: Self { self }

        var nombre: String {
            switch self {
            case .casa: String(localized: "Casa")
            case .cuidado: String(localized: "Cuidado")
            case .comida: String(localized: "Comida")
            case .movimiento: String(localized: "Movimiento")
            case .gustos: String(localized: "Mente y gustos")
            case .pendientes: String(localized: "Pendientes")
            }
        }

        var iconos: [Icono] {
            switch self {
            case .casa: [.cama, .plato, .camisa, .planta, .pan, .escoba, .basura, .lavadora, .llaves]
            case .cuidado: [.ducha, .cepillo, .pastilla, .jabon, .peine, .crema, .corazon]
            case .comida: [.tazon, .vaso, .cubiertos, .manzana, .cafe, .olla]
            case .movimiento: [.caminar, .estirar, .pesas, .bici, .balon, .nadar, .tenis]
            case .gustos: [.libro, .luna, .estrella, .lapiz, .musica, .pincel, .soleado, .respirar]
            case .pendientes: [.telefono, .huella, .sobre, .compu, .cartera]
            }
        }
    }
}
