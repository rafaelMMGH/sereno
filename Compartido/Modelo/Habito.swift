import Foundation

/// Lo que se puede decir de un hábito a partir de sus marcas.

enum Etapa: Int, CaseIterable, Identifiable, Sendable {
    case empezando, tomandoForma, yaEsTuyo

    init(veces: Int) {
        self = switch veces {
        case ..<20: .empezando
        case ..<60: .tomandoForma
        default: .yaEsTuyo
        }
    }

    var id: Int { rawValue }

    var nombre: String { String(localized: texto) }

    private var texto: String.LocalizationValue {
        switch self {
        case .empezando: "Empezando"
        case .tomandoForma: "Tomando forma"
        case .yaEsTuyo: "Ya es tuyo"
        }
    }
}

/// Un cuadro de la cuadrícula de semanas.
enum Cuadro: Sendable {
    case hecho, aMedias, sinHacer, descanso
    /// Hoy, si aún no se ha hecho.
    case hoy
    /// Días que no han llegado, de antes de empezar o en pausa.
    case fuera
}

extension Actividad {
    /// Los días en que se completó.
    var veces: Int { Set(marcas.lazy.filter(\.completa).map(\.dia)).count }

    var etapa: Etapa { Etapa(veces: veces) }

    /// El primer día que cuenta: cuando se creó o, si se marcó un día anterior, ese.
    var inicio: Dia {
        let creada = Dia(clave: creadaEl)
        return marcas.map { Dia(clave: $0.dia) }.min().map { min($0, creada) } ?? creada
    }

    /// «40 veces desde el 12 de octubre»
    var resumenDeVeces: String {
        guard let primera = marcas.lazy.filter(\.completa).map({ Dia(clave: $0.dia) }).min() else { return String(localized: "Aún sin marcar") }
        return String(localized: "\(veces) veces desde el \(primera.diaYMes)")
    }

    /// Las últimas semanas, de lunes a domingo; la de hoy es la última.
    func cuadricula(semanas: Int = 11, hoy: Dia) -> [[Cuadro]] {
        let porDia = Dictionary(marcas.map { ($0.dia, $0.completa) }) { $0 || $1 }
        let creada = Dia(clave: creadaEl)
        let primerLunes = hoy.sumando(-hoy.diaDeSemana.rawValue - 7 * (semanas - 1))
        return (0..<semanas).map { semana in
            (0..<7).map { d in
                let dia = primerLunes.sumando(semana * 7 + d)
                if let completa = porDia[dia.clave] { return completa ? .hecho : .aMedias }
                // De antes de crearla solo se ven los que se marcaron: los demás no faltaron.
                if dia > hoy || dia < creada || pausa(en: dia) != nil { return .fuera }
                if !toca(dia) { return .descanso }
                if dia == hoy { return .hoy }
                return porSemana == nil ? .sinHacer : .descanso
            }
        }
    }

    /// Cuántos días se hizo cada una de esas semanas. Sin valor si aún no empezaba o estuvo en pausa.
    static func porSemana(_ cuadricula: [[Cuadro]]) -> [Int?] {
        cuadricula.map { semana in
            semana.allSatisfy { $0 == .fuera } ? nil : semana.count { $0 == .hecho }
        }
    }

    /// «Te queda 1, el día que quieras.»
    func textoDeLaSemana(hoy: Dia) -> (titulo: String, detalle: String)? {
        guard let porSemana else { return nil }
        let van = hechas(enLaSemanaDe: hoy), faltan = porSemana - van
        return (
            String(localized: "\(van) de \(porSemana) esta semana"),
            faltan > 0
                ? String(localized: "Te quedan \(faltan), el día que quieras.")
                : String(localized: "Semana cumplida. Vuelve el lunes.")
        )
    }

    /// Un día de la semana que se deja pasar siempre, mientras los demás se cumplen.
    /// Mira las últimas cuatro semanas completas, sin contar hoy.
    func descansoSugerido(hoy: Dia) -> DiaDeSemana? {
        let periodo = (1...28).map { hoy.sumando(-$0) }
        guard esHabito, porSemana == nil, dias.count > 1, periodo.last! >= inicio,
              pausa(en: hoy) == nil, periodo.allSatisfy({ pausa(en: $0) == nil })
        else { return nil }
        let hechos = Set(marcas.map(\.dia))
        return DiaDeSemana.allCases.first { candidato in
            guard dias.contains(candidato.rawValue), !descansosRechazados.contains(candidato.rawValue) else { return false }
            let suyos = periodo.filter { $0.diaDeSemana == candidato }
            let otros = periodo.filter { $0.diaDeSemana != candidato && toca($0) }
            return suyos.allSatisfy { !hechos.contains($0.clave) }
                && otros.count { hechos.contains($0.clave) } * 2 >= otros.count
        }
    }

    /// «En pausa hasta el martes 29» y cómo vuelve.
    func textoDePausa(_ pausa: Pausa, hoy: Dia) -> (titulo: String, detalle: String) {
        guard let vuelve = pausa.vuelve.map(Dia.init(clave:)) else {
            return (String(localized: "En pausa"), String(localized: "Vuelve cuando tú quieras."))
        }
        // Lejos, el número del día solo no basta.
        let cuando = vuelve <= hoy.sumando(7) ? vuelve.corto : vuelve.diaYMes
        let suyo = todoElDia ? String(localized: "día") : momento.nombre.conMinuscula
        return (
            String(localized: "En pausa hasta el \(cuando)"),
            !todoElDia && dias.contains(vuelve.diaDeSemana.rawValue)
                ? String(localized: "Ese día vuelve solo a tu \(suyo).")
                : String(localized: "Después vuelve solo a tu \(suyo).")
        )
    }

    /// Lo que se pierde al quitarlo.
    var avisoAlQuitar: String {
        switch veces {
        case 0: String(localized: "Se borra y no se puede recuperar.")
        case 1: String(localized: "Se borra con la vez que lo marcaste y no se puede recuperar.")
        default: String(localized: "Se borra con sus \(veces) veces y no se puede recuperar.")
        }
    }

    /// «De noche, después de lavarme los dientes» o «De noche, 1 h después de…»
    func descripcion(ancla: Actividad?) -> String {
        var texto = switch momento {
        case .manana: String(localized: "Por la mañana")
        case .tarde: String(localized: "Por la tarde")
        case .noche: todoElDia ? String(localized: "Todo el día") : String(localized: "De noche")
        }
        if let ancla {
            texto = if let espera {
                String(localized: "\(texto), \(Espera.tiempo(espera)) después de \(ancla.nombre.enFrase)")
            } else {
                String(localized: "\(texto), después de \(ancla.nombre.enFrase)")
            }
        }
        if vecesAlDia > 1 { texto += ". " + String(localized: "\(vecesAlDia) veces al día") }
        if let porSemana { return texto + ". " + String(localized: "\(porSemana) veces por semana") }
        let tocan = DiaDeSemana.allCases.filter { dias.contains($0.rawValue) }
        let descansa = DiaDeSemana.allCases.filter { !dias.contains($0.rawValue) }
        switch descansa.count {
        case 0: break
        case 1, 2: texto = String(localized: "\(texto). Todos los días menos los \(descansa.map(\.plural).enLista)")
        default: texto += ". " + tocan.map(\.nombre).enLista.conMayuscula
        }
        return texto
    }
}
