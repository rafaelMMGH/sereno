import Foundation
import SwiftData
import WidgetKit

/// Lo que se puede hacer con las actividades. Las pantallas no tocan el contexto directamente.
@MainActor
struct Diario {
    let contexto: ModelContext

    func alternar(_ actividad: Actividad, en dia: Dia) throws {
        try marcar(actividad, hecha: !actividad.hecha(dia), en: dia)
    }

    /// Repetirlo no cambia nada.
    func marcar(_ actividad: Actividad, hecha: Bool, en dia: Dia, ahora: Date = .now) throws {
        let previas = actividad.marcas.filter { $0.dia == dia.clave }
        guard previas.isEmpty == hecha else { return }
        if hecha {
            contexto.insert(Marca(dia: dia, actividad: actividad, cuando: Dia(fecha: ahora) == dia ? ahora : nil))
        } else {
            actividad.marcas.removeAll { $0.dia == dia.clave }
            previas.forEach(contexto.delete)
        }
        try guardar()
    }

    func descansar(_ dia: DiaDeSemana, de actividad: Actividad) throws {
        actividad.dias.removeAll { $0 == dia.rawValue }
        try guardar()
    }

    func noDescansar(_ dia: DiaDeSemana, de actividad: Actividad) throws {
        actividad.descansosRechazados.append(dia.rawValue)
        try guardar()
    }

    /// Agrega una actividad justo después de su ancla, o al final del momento si no tiene.
    @discardableResult
    func agregar(
        _ nombre: String,
        icono: Icono? = nil,
        momento: Momento,
        frecuencia: Frecuencia,
        despuesDe ancla: Actividad? = nil,
        espera: Int? = nil,
        hoy: Dia
    ) throws -> Actividad {
        let ancla = frecuencia == .soloHoy ? nil : ancla
        let orden = try hacerLugar(en: momento, despuesDe: ancla)
        let nueva = Actividad(
            nombre: nombre.trimmingCharacters(in: .whitespacesAndNewlines),
            icono: icono,
            momento: momento,
            orden: orden,
            frecuencia: frecuencia,
            despuesDe: ancla?.id,
            espera: ancla == nil ? nil : espera,
            hoy: hoy
        )
        contexto.insert(nueva)
        try guardar()
        return nueva
    }

    /// Cambia un hábito sin tocar su historial. Solo lo mueve de lugar si cambió de momento o de ancla.
    func cambiar(
        _ actividad: Actividad,
        nombre: String,
        icono: Icono?,
        momento: Momento,
        dias: Set<DiaDeSemana>,
        despuesDe ancla: Actividad?,
        espera: Int? = nil
    ) throws {
        let cambiaMomento = momento != actividad.momento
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
        actividad.momento = momento
        actividad.dias = dias.map(\.rawValue).sorted()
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
    private func hacerLugar(en momento: Momento, despuesDe ancla: Actividad?) throws -> Int {
        let delMomento = try contexto.fetch(FetchDescriptor<Actividad>()).filter { $0.momento == momento }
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

/// Lo que toca en un momento de un día.
struct Lista {
    let habitos: [Actividad]
    let soloHoy: [Actividad]

    init(_ actividades: [Actividad], momento: Momento, dia: Dia) {
        let tocan = actividades
            // Lo que se hizo ese día se queda a la vista, aunque luego se pausara o cambiara de días.
            .filter { $0.momento == momento && ($0.toca(dia) || $0.hecha(dia)) }
            .sorted { $0.orden < $1.orden }
        habitos = tocan.filter(\.esHabito)
        soloHoy = tocan.filter { !$0.esHabito }
    }

    var todas: [Actividad] { habitos + soloHoy }

    /// Para los avisos. En Hoy lo dicen las líneas.
    static func estado(faltan: Int) -> String {
        switch faltan {
        case 0: String(localized: "Todo hecho. No hay nada más que mirar aquí.")
        case 1: String(localized: "Queda 1, cuando puedas.")
        default: String(localized: "Quedan \(faltan), a tu paso.")
        }
    }
}
