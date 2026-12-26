import Foundation

/// Cómo se dice cada idea. Siempre como pregunta o dato: nunca como un regaño.
extension Idea {
    private var suMomento: String { momento.nombre.conMinuscula }

    var titulo: String {
        switch cambio {
        case .momento(let otro, _): String(localized: "¿Pasar «\(nombre)» a la \(otro.nombre.conMinuscula)?")
        case .veces(let cuantas, _): String(localized: "¿\(cuantas) veces al día en «\(nombre)»?")
        case .porSemana(let cuantas, _): String(localized: "¿«\(nombre)», \(cuantas) veces por semana?")
        case .despues(_, let otra, _, _, _): String(localized: "¿«\(nombre)» justo después de «\(otra)»?")
        case .pausar: String(localized: "¿Pausar «\(nombre)»?")
        case .nueva: String(localized: "«\(nombre)» ya es tuyo")
        }
    }

    var detalle: String {
        switch cambio {
        case .momento(let otro, let veces):
            String(localized: "Está en la \(suMomento), pero \(veces.count { $0.momento == otro }) de tus últimas \(veces.count) veces la hiciste en la \(otro.nombre.conMinuscula).")
        case .veces(let cuantas, let meta):
            String(localized: "Pides \(meta), y casi siempre llegas a \(cuantas). Con \(cuantas) también cuenta el día.")
        case .porSemana(let cuantas, _):
            String(localized: "Está a diario, y en el último mes la hiciste unas \(cuantas) veces por semana.")
        case .despues: String(localized: "Casi siempre las haces en ese orden.")
        case .pausar(let semanas, _):
            String(localized: "Lleva \(semanas) semanas sin marcarse. Tu avance se queda y vuelve cuando quieras.")
        case .nueva: String(localized: "La haces casi sin pensarlo. ¿Hay algo nuevo que quieras empezar?")
        }
    }

    /// El botón que la acepta.
    var si: String {
        switch cambio {
        case .momento(let otro, _): String(localized: "Pasar a la \(otro.nombre.conMinuscula)")
        case .veces(let cuantas, _), .porSemana(let cuantas, _): String(localized: "Cambiar a \(cuantas)")
        case .despues: String(localized: "Ponerla después")
        case .pausar: String(localized: "Ponerla en pausa")
        case .nueva: String(localized: "Agregar algo")
        }
    }

    /// El que la deja pasar.
    var no: String {
        switch cambio {
        case .veces(_, let meta): String(localized: "Seguir con \(meta)")
        case .nueva: String(localized: "Ahora no")
        default: String(localized: "Dejarla así")
        }
    }

    /// Lo que se dice después de aceptarla.
    var listo: (titulo: String, detalle: String) {
        let seQuedan = String(localized: "Tus \(hechas) veces se quedan.")
        return switch cambio {
        case .momento(let otro, _): (String(localized: "Ahora está en la \(otro.nombre.conMinuscula)"), seQuedan)
        case .veces(let cuantas, _): (String(localized: "Ahora son \(cuantas) veces al día"), String(localized: "Lo de otros días se queda como fue."))
        case .porSemana(let cuantas, _): (String(localized: "Ahora son \(cuantas) veces por semana"), seQuedan)
        case .despues(_, let otra, _, _, _): (String(localized: "Ahora va después de \(otra.enFrase)"), seQuedan)
        case .pausar, .nueva: (String(localized: "En pausa"), String(localized: "Vuelve cuando tú quieras."))
        }
    }

    /// Lo que se dice después de dejarla pasar.
    var igual: (titulo: String, detalle: String) {
        let titulo = clase == .momento ? String(localized: "Se queda en la \(suMomento)") : String(localized: "Se queda como está")
        return (titulo, String(localized: "Esta idea no vuelve a salir."))
    }

    // MARK: El porqué

    /// De dónde sale.
    var fuente: String {
        switch cambio {
        case .momento(_, let veces): String(localized: "Tus últimas \(veces.count) veces de «\(nombre)».")
        case .despues(_, _, _, _, let total): String(localized: "Tus últimas \(total) veces de «\(nombre)».")
        case .veces: String(localized: "Tus últimas dos semanas de «\(nombre)».")
        case .porSemana, .pausar, .nueva: String(localized: "Tus últimas cuatro semanas de «\(nombre)».")
        }
    }

    /// Los números que la sostienen.
    var datos: [(numero: Int, texto: String)] {
        switch cambio {
        case .momento(let otro, let veces):
            [otro, momento].map { m in (veces.count { $0.momento == m }, String(localized: "en la \(m.nombre.conMinuscula)")) }.filter { $0.0 > 0 }
        case .despues(_, _, _, let justo, let total):
            [(justo, String(localized: "justo después")), (total - justo, String(localized: "en otro orden"))].filter { $0.0 > 0 }
        default: []
        }
    }

    /// Qué cambia, qué se queda igual y cómo se calculó.
    var puntos: [(icono: String, texto: String)] {
        let igual = ("calendar", String(localized: "Tus \(hechas) veces y tu avance se quedan igual."))
        let conHoras = ("iphone", String(localized: "Se calcula en tu iPhone con la hora en que marcas. Lo que corriges otro día no cuenta."))
        let conDias = ("iphone", String(localized: "Se calcula en tu iPhone con los días que marcas."))
        return switch cambio {
        case .momento(let otro, _):
            [("arrow.right.circle", String(localized: "Saldrá al final de tu \(otro.nombre.conMinuscula). Puedes ordenarla luego.")), igual, conHoras]
        case .veces: [("calendar", String(localized: "Lo de otros días se queda como fue.")), conDias]
        case .porSemana:
            [("arrow.right.circle", String(localized: "La haces los días que quieras. Al completar la semana, descansa hasta el lunes.")), igual, conDias]
        case .despues(_, let otra, _, _, _):
            [("arrow.right.circle", String(localized: "Saldrá justo después de «\(otra)», sin avisos nuevos.")), igual, conHoras]
        case .pausar:
            [("pause.circle", String(localized: "No saldrá en Hoy ni contará en Ritmo. La retomas desde su página.")), igual, conDias]
        case .nueva: [("plus.circle", String(localized: "Se queda en tu lista, como siempre.")), conDias]
        }
    }
}
