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

    var nombre: String {
        switch self {
        case .empezando: "Empezando"
        case .tomandoForma: "Tomando forma"
        case .yaEsTuyo: "Ya es tuyo"
        }
    }
}

/// Un cuadro de la cuadrícula de semanas.
enum Cuadro: Sendable {
    case hecho, sinHacer, descanso
    /// Hoy, si aún no se ha hecho.
    case hoy
    /// Días que no han llegado, de antes de empezar o en pausa.
    case fuera
}

extension Actividad {
    /// Por día: si la app y un widget marcaran lo mismo a la vez, cuenta una sola.
    var veces: Int { Set(marcas.map(\.dia)).count }

    var etapa: Etapa { Etapa(veces: veces) }

    /// El primer día que cuenta: cuando se creó o, si se corrigió un día anterior, ese.
    var inicio: Dia {
        let creada = Dia(clave: creadaEl)
        return marcas.map { Dia(clave: $0.dia) }.min().map { min($0, creada) } ?? creada
    }

    /// «40 veces desde el 12 de octubre»
    var resumenDeVeces: String {
        guard let primera = marcas.map({ Dia(clave: $0.dia) }).min() else { return "Aún sin marcar" }
        return "\(veces) \(veces == 1 ? "vez" : "veces") desde el \(primera.diaYMes)"
    }

    /// Las últimas semanas, de lunes a domingo; la de hoy es la última.
    func cuadricula(semanas: Int = 11, hoy: Dia) -> [[Cuadro]] {
        let hechos = Set(marcas.map(\.dia))
        let inicio = inicio
        let primerLunes = hoy.sumando(-hoy.diaDeSemana.rawValue - 7 * (semanas - 1))
        return (0..<semanas).map { semana in
            (0..<7).map { d in
                let dia = primerLunes.sumando(semana * 7 + d)
                if hechos.contains(dia.clave) { return .hecho }
                if dia > hoy || dia < inicio || pausa(en: dia) != nil { return .fuera }
                if !toca(dia) { return .descanso }
                return dia == hoy ? .hoy : .sinHacer
            }
        }
    }

    /// Un día de la semana que se deja pasar siempre, mientras los demás se cumplen.
    /// Mira las últimas cuatro semanas completas, sin contar hoy.
    func descansoSugerido(hoy: Dia) -> DiaDeSemana? {
        let periodo = (1...28).map { hoy.sumando(-$0) }
        guard esHabito, dias.count > 1, periodo.last! >= inicio,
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
            return ("En pausa", "Vuelve cuando tú quieras.")
        }
        // Lejos, el número del día solo no basta.
        let cuando = vuelve <= hoy.sumando(7) ? vuelve.corto : vuelve.diaYMes
        let inicio = dias.contains(vuelve.diaDeSemana.rawValue) ? "Ese día" : "Después"
        return ("En pausa hasta el \(cuando)", "\(inicio) vuelve solo a tu \(momento.nombre.conMinuscula).")
    }

    /// Lo que se pierde al quitarlo.
    var avisoAlQuitar: String {
        switch veces {
        case 0: "Se borra y no se puede recuperar."
        case 1: "Se borra con la vez que lo marcaste y no se puede recuperar."
        default: "Se borra con sus \(veces) veces y no se puede recuperar."
        }
    }

    /// «De noche, después de lavarme los dientes» o «De noche, 1 h después de…»
    func descripcion(ancla: Actividad?) -> String {
        var texto = switch momento {
        case .manana: "Por la mañana"
        case .tarde: "Por la tarde"
        case .noche: "De noche"
        }
        if let ancla {
            let espera = espera.map { Espera.tiempo($0) + " " } ?? ""
            texto += ", \(espera)después de \(ancla.nombre.conMinuscula)"
        }
        let tocan = DiaDeSemana.allCases.filter { dias.contains($0.rawValue) }
        let descansa = DiaDeSemana.allCases.filter { !dias.contains($0.rawValue) }
        func lista(_ nombres: [String]) -> String {
            nombres.formatted(.list(type: .and).locale(Locale(identifier: "es_MX")))
        }
        switch descansa.count {
        case 0: break
        case 1, 2: texto += ". Todos los días menos los " + lista(descansa.map(\.plural))
        default: texto += ". " + lista(tocan.map(\.nombre)).conMayuscula
        }
        return texto
    }
}
