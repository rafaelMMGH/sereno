import Foundation
import SwiftData
import WidgetKit

/// Lo que se puede hacer con las actividades. Las pantallas no tocan el contexto directamente.
@MainActor
struct Diario {
    let contexto: ModelContext

    /// Una vez más; y si ya está completa, vuelve a cero.
    func alternar(_ actividad: Actividad, en dia: Dia) throws {
        try anotar(actividad, cuantas: actividad.hecha(dia) ? 0 : actividad.cuenta(dia) + 1, en: dia)
    }

    /// Una vez más o una menos.
    func avanzar(_ actividad: Actividad, _ adelante: Bool, en dia: Dia, ahora: Date = .now) throws {
        try anotar(actividad, cuantas: actividad.cuenta(dia) + (adelante ? 1 : -1), en: dia, ahora: ahora)
    }

    /// Todas las veces del día o ninguna.
    func marcar(_ actividad: Actividad, hecha: Bool, en dia: Dia, ahora: Date = .now) throws {
        try anotar(actividad, cuantas: hecha ? actividad.meta(dia) : 0, en: dia, ahora: ahora)
    }

    /// Deja la cuenta del día en ese número. Repetirlo no cambia nada.
    func anotar(_ actividad: Actividad, cuantas: Int, en dia: Dia, ahora: Date = .now) throws {
        guard poner(actividad, cuantas: cuantas, en: dia, ahora: ahora) else { return }
        try guardar()
    }

    /// Completa unos días y vacía otros, todo de una vez.
    func corregir(_ actividad: Actividad, _ dias: [Dia: Bool], ahora: Date = .now) throws {
        var cambio = false
        for (dia, hecha) in dias where poner(actividad, cuantas: hecha ? actividad.meta(dia) : 0, en: dia, ahora: ahora) { cambio = true }
        if cambio { try guardar() }
    }

    /// Dice si cambió algo.
    private func poner(_ actividad: Actividad, cuantas: Int, en dia: Dia, ahora: Date) -> Bool {
        let meta = actividad.meta(dia), cuantas = min(max(cuantas, 0), meta)
        guard cuantas != actividad.cuenta(dia) else { return false }
        let cuando = Dia(fecha: ahora) == dia ? ahora : nil
        let previas = actividad.marcas.filter { $0.dia == dia.clave }
        guard cuantas > 0 else {
            actividad.marcas.removeAll { $0.dia == dia.clave }
            previas.forEach(contexto.delete)
            return true
        }
        if previas.isEmpty {
            contexto.insert(Marca(dia: dia, actividad: actividad, cuando: cuando, cuantas: cuantas, meta: meta))
        }
        for previa in previas {
            // La hora que cuenta es la de la última vez.
            if cuantas > previa.cuantas, let cuando { previa.cuando = cuando }
            previa.cuantas = cuantas
        }
        return true
    }

    func descansar(_ dia: DiaDeSemana, de actividad: Actividad) throws {
        actividad.dias.removeAll { $0 == dia.rawValue }
        try guardar()
    }

    func noDescansar(_ dia: DiaDeSemana, de actividad: Actividad) throws {
        actividad.descansosRechazados.append(dia.rawValue)
        try guardar()
    }

    /// Agrega una actividad justo después de su ancla, o al final del momento si no tiene. Sin momento, es de todo el día.
    @discardableResult
    func agregar(
        _ nombre: String,
        icono: Icono? = nil,
        momento: Momento?,
        frecuencia: Frecuencia,
        vecesAlDia: Int = 1,
        despuesDe ancla: Actividad? = nil,
        espera: Int? = nil,
        hoy: Dia
    ) throws -> Actividad {
        let ancla = frecuencia == .soloHoy || momento == nil ? nil : ancla
        let orden = try hacerLugar(en: momento, despuesDe: ancla)
        let nueva = Actividad(
            nombre: nombre.trimmingCharacters(in: .whitespacesAndNewlines),
            icono: icono,
            momento: momento ?? .noche,
            orden: orden,
            frecuencia: frecuencia,
            vecesAlDia: vecesAlDia,
            despuesDe: ancla?.id,
            espera: ancla == nil ? nil : espera,
            hoy: hoy
        )
        nueva.mover(a: momento)
        contexto.insert(nueva)
        try guardar()
        return nueva
    }

    /// Cambia un hábito sin tocar su historial. Solo lo mueve de lugar si cambió de momento o de ancla.
    func cambiar(
        _ actividad: Actividad,
        nombre: String,
        icono: Icono?,
        momento: Momento?,
        dias: Set<DiaDeSemana>,
        porSemana: Int? = nil,
        vecesAlDia: Int = 1,
        despuesDe ancla: Actividad?,
        espera: Int? = nil,
        hoy: Dia = .hoy()
    ) throws {
        let ancla = momento == nil ? nil : ancla
        let cambiaMomento = momento != (actividad.todoElDia ? nil : actividad.momento)
        let cambiaAncla = ancla?.id != actividad.despuesDe
        if cambiaMomento {
            try soltar(actividad)
        }
        if let ancla, ancla.despuesDe == actividad.id {
            ancla.despuesDe = nil
            ancla.espera = nil
        }
        if cambiaMomento || (cambiaAncla && ancla != nil) {
            actividad.orden = try hacerLugar(en: momento, despuesDe: ancla)
        }
        actividad.nombre = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        actividad.iconoElegido = icono
        actividad.mover(a: momento)
        actividad.dias = dias.map(\.rawValue).sorted()
        actividad.porSemana = porSemana
        if vecesAlDia != actividad.vecesAlDia {
            actividad.vecesAlDia = vecesAlDia
            // Lo que va de hoy se mide con lo nuevo; lo de antes se queda como fue.
            for marca in actividad.marcas where marca.dia == hoy.clave {
                marca.meta = vecesAlDia
                marca.cuantas = min(marca.cuantas, vecesAlDia)
            }
        }
        actividad.despuesDe = ancla?.id
        actividad.espera = ancla == nil ? nil : espera
        try guardar()
    }

    /// Borra la actividad con todas sus marcas.
    func quitar(_ actividad: Actividad) throws {
        try soltar(actividad)
        contexto.delete(actividad)
        try guardar()
    }

    /// Desde hoy y hasta el día en que vuelve; sin él, hasta que se retome.
    func pausar(_ actividad: Actividad, hoy: Dia, vuelve: Dia?) throws {
        actividad.pausas.append(Pausa(desde: hoy.clave, vuelve: vuelve?.clave))
        try guardar()
    }

    func retomar(_ actividad: Actividad, hoy: Dia) throws {
        actividad.pausas = actividad.pausas.compactMap { pausa in
            guard pausa.incluye(hoy) else { return pausa }
            return pausa.desde == hoy.clave ? nil : Pausa(desde: pausa.desde, vuelve: hoy.clave)
        }
        try guardar()
    }

    /// Cómo está cada actividad, sin contar sus marcas: para poder deshacer un cambio.
    func formas() throws -> [UUID: Forma] {
        Dictionary(try contexto.fetch(FetchDescriptor<Actividad>()).map { ($0.id, Forma($0)) }) { a, _ in a }
    }

    /// Regresa a como estaba antes lo que cambió, salvo lo que se volvió a cambiar después.
    func volver(a antes: [UUID: Forma], desde despues: [UUID: Forma], hoy: Dia) throws {
        for actividad in try contexto.fetch(FetchDescriptor<Actividad>()) {
            guard let era = antes[actividad.id], let quedo = despues[actividad.id], era != quedo, Forma(actividad) == quedo else { continue }
            era.poner(en: actividad)
            for marca in actividad.marcas where marca.dia == hoy.clave { marca.meta = era.vecesAlDia }
        }
        try guardar()
    }

    /// Acomoda los hábitos en el orden en que vienen. Sin momento van los de todo el día.
    /// Los que cambian de momento, o quedan antes de aquello en lo que se apoyaban, dejan de apoyarse en eso.
    func ordenar(_ grupos: [(momento: Momento?, habitos: [Actividad])]) throws {
        for (momento, habitos) in grupos {
            for actividad in habitos where momento != (actividad.todoElDia ? nil : actividad.momento) {
                try soltar(actividad)
                actividad.despuesDe = nil
                actividad.espera = nil
                actividad.mover(a: momento)
            }
        }
        for (_, habitos) in grupos {
            var vistos = Set<UUID>()
            for (i, actividad) in habitos.enumerated() {
                actividad.orden = i
                if let ancla = actividad.despuesDe, !vistos.contains(ancla), habitos.contains(where: { $0.id == ancla }) {
                    actividad.despuesDe = nil
                    actividad.espera = nil
                }
                vistos.insert(actividad.id)
            }
        }
        try guardar()
    }

    /// Cambia todo lo que hay por lo de otra base.
    func reemplazar(con otra: ModelContext) throws {
        let nuevas = try otra.fetch(FetchDescriptor<Actividad>())
        do {
            try contexto.fetch(FetchDescriptor<Marca>()).forEach(contexto.delete)
            try contexto.fetch(FetchDescriptor<Actividad>()).forEach(contexto.delete)
            for vieja in nuevas {
                let nueva = Actividad(igualA: vieja)
                contexto.insert(nueva)
                for marca in vieja.marcas {
                    contexto.insert(Marca(dia: Dia(clave: marca.dia), actividad: nueva, cuando: marca.cuando, cuantas: marca.cuantas, meta: marca.meta))
                }
            }
            try guardar()
        } catch {
            contexto.rollback()
            throw error
        }
    }

    private func guardar() throws {
        try contexto.save()
        WidgetCenter.shared.reloadAllTimelines()
        Agenda.ponerAlDia(contexto)
    }

    /// Lo que se apoyaba en esta actividad deja de hacerlo.
    private func soltar(_ actividad: Actividad) throws {
        for otra in try contexto.fetch(FetchDescriptor<Actividad>()) where otra.despuesDe == actividad.id {
            otra.despuesDe = nil
            otra.espera = nil
        }
    }

    /// El orden justo después del ancla, recorriendo las demás; sin ancla, el final.
    private func hacerLugar(en momento: Momento?, despuesDe ancla: Actividad?) throws -> Int {
        let delMomento = try contexto.fetch(FetchDescriptor<Actividad>()).filter { $0.momento == momento ?? .noche }
        guard let ancla else { return (delMomento.map(\.orden).max() ?? -1) + 1 }
        let orden = ancla.orden + 1
        for otra in delMomento where otra.orden >= orden { otra.orden += 1 }
        return orden
    }

    /// Guarda de una vez lo elegido en la bienvenida, después de lo que ya hubiera.
    func empezar(con eleccion: Eleccion, hoy: Dia) throws {
        for momento in Momento.allCases {
            let desde = try hacerLugar(en: momento, despuesDe: nil)
            for (i, nombre) in eleccion.lista(momento).enumerated() {
                contexto.insert(Actividad(nombre: nombre, momento: momento, orden: desde + i, frecuencia: .diario, hoy: hoy))
            }
        }
        try guardar()
    }
}

/// Lo que se puede cambiar de una actividad sin tocar su historial.
struct Forma: Equatable, Sendable {
    let momento: Momento?
    let orden: Int
    let dias: [Int]
    let porSemana: Int?
    let vecesAlDia: Int
    let despuesDe: UUID?
    let espera: Int?
    let pausas: [Pausa]

    init(_ actividad: Actividad) {
        momento = actividad.todoElDia ? nil : actividad.momento
        orden = actividad.orden
        dias = actividad.dias
        porSemana = actividad.porSemana
        vecesAlDia = actividad.vecesAlDia
        despuesDe = actividad.despuesDe
        espera = actividad.espera
        pausas = actividad.pausas
    }

    fileprivate func poner(en actividad: Actividad) {
        actividad.mover(a: momento)
        actividad.orden = orden
        actividad.dias = dias
        actividad.porSemana = porSemana
        actividad.vecesAlDia = vecesAlDia
        actividad.despuesDe = despuesDe
        actividad.espera = espera
        actividad.pausas = pausas
    }
}

/// Lo que toca en un momento de un día.
struct Lista {
    let habitos: [Actividad]
    let soloHoy: [Actividad]

    init(_ actividades: [Actividad], momento: Momento, dia: Dia) {
        let tocan = actividades
            // Lo que se hizo ese día se queda a la vista, aunque luego se pausara o cambiara de días.
            .filter { $0.sale(en: momento) && ($0.toca(dia) || $0.cuenta(dia) > 0) }
            // Lo de todo el día va al final, en el mismo lugar los tres momentos.
            .sorted { ($0.todoElDia ? 1 : 0, $0.orden) < ($1.todoElDia ? 1 : 0, $1.orden) }
        habitos = tocan.filter(\.esHabito)
        soloHoy = tocan.filter { !$0.esHabito }
    }

    var todas: [Actividad] { habitos + soloHoy }

    /// Todo un día, cada cosa una sola vez: por momentos y, al final, lo de todo el día.
    static func delDia(_ actividades: [Actividad], _ dia: Dia) -> [(titulo: String, actividades: [Actividad])] {
        let momentos = Momento.allCases.map { momento in
            (momento.nombre, Lista(actividades.filter { !$0.todoElDia }, momento: momento, dia: dia).todas)
        }
        let restantes = Lista(actividades.filter(\.todoElDia), momento: .noche, dia: dia).todas
        return (momentos + [(String(localized: "Todo el día"), restantes)]).filter { !$0.1.isEmpty }
    }

    /// Para los avisos. En Hoy lo dicen las líneas.
    static func estado(faltan: Int) -> String {
        switch faltan {
        case 0: String(localized: "Todo hecho. No hay nada más que mirar aquí.")
        case 1: String(localized: "Queda 1, cuando puedas.")
        default: String(localized: "Quedan \(faltan), a tu paso.")
        }
    }
}
