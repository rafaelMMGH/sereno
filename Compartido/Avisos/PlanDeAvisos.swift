import Foundation

/// Un aviso por llegar.
struct Aviso: Hashable, Sendable {
    enum Tipo: String, Sendable { case momento, espera, semana }

    /// Lo que lleva dentro, para saber qué hacer cuando se toca.
    enum Dato { static let dia = "dia", momento = "momento", actividad = "actividad", semana = "semana" }

    let id: String
    let tipo: Tipo
    let titulo: String
    let texto: String
    let fecha: Date
    let datos: [String: String]

    static func id(_ momento: Momento, _ dia: Dia) -> String { "momento.\(momento.rawValue).\(dia.clave)" }
    static func id(espera actividad: UUID, _ dia: Dia) -> String { "espera.\(actividad.uuidString).\(dia.clave)" }
    static func id(semana lunes: Dia) -> String { "semana.\(lunes.clave)" }
}

/// Todo lo que hay que avisar, visto desde ahora. Se rehace completo cada vez que algo cambia.
struct PlanDeAvisos: Sendable {
    /// El iPhone guarda hasta 64 avisos por app.
    static let maximo = 60
    /// Hasta cuántos días se adelantan, por si la app no se abre.
    static let dias = 30

    let avisos: [Aviso]
    /// Los que, si ya llegaron, todavía dicen algo cierto.
    let vigentes: Set<String>

    init(_ actividades: [Actividad], ajustes: AjustesDeAvisos, ahora: Date) {
        let hoy = Dia(fecha: ahora)
        let faltan = Dictionary(uniqueKeysWithValues: Momento.allCases.map { momento in
            // Lo de todo el día se avisa una sola vez, con lo de la noche.
            (momento, Lista(actividades, momento: momento, dia: hoy).todas.filter { $0.momento == momento && !$0.hecha(hoy) })
        })
        vigentes = Set(Momento.allCases.filter { !faltan[$0]!.isEmpty }.map { Aviso.id($0, hoy) })
            .union(faltan.values.joined().map { Aviso.id(espera: $0.id, hoy) })
            // El de esta semana, si ya llegó, y el de la anterior.
            .union([hoy.lunes, hoy.lunes.sumando(-7)].map(Aviso.id(semana:)))

        var avisos: [Aviso] = []
        if ajustes.silenciado != hoy.clave {
            for espera in Espera.pendientes(actividades, dia: hoy, ahora: ahora) {
                avisos.append(Aviso(
                    id: Aviso.id(espera: espera.actividad.id, hoy),
                    tipo: .espera,
                    titulo: espera.actividad.nombre,
                    texto: String(localized: "Pasó \(Espera.tiempo(espera.actividad.espera ?? 0)) desde \(espera.ancla.nombre)."),
                    fecha: espera.fecha,
                    datos: [
                        Aviso.Dato.dia: hoy.clave,
                        Aviso.Dato.momento: espera.actividad.momento.rawValue,
                        Aviso.Dato.actividad: espera.actividad.id.uuidString,
                    ]
                ))
            }
        }

        let ordenadas = actividades.sorted { ($0.esHabito ? 0 : 1, $0.orden) < ($1.esHabito ? 0 : 1, $1.orden) }
        let delMomento = Dictionary(grouping: ordenadas, by: \.momento)
        for momento in Momento.allCases where ajustes.prendidos.contains(momento) {
            let hora = ajustes.hora(momento)
            for d in 0..<Self.dias {
                let dia = hoy.sumando(d)
                let fecha = dia.fecha(hora: hora.hora, minuto: hora.minuto)
                guard fecha > ahora, dia.clave != ajustes.silenciado else { continue }
                // Lo de otros días aún no se ha hecho: basta con saber si toca.
                let quedan = d == 0 ? faltan[momento]! : (delMomento[momento] ?? []).filter { $0.toca(dia) }
                if quedan.isEmpty {
                    let hizoAlgo = d == 0 && !Lista(actividades, momento: momento, dia: hoy).todas.allSatisfy { $0.momento != momento }
                    guard hizoAlgo, !ajustes.soloSiFalta else { continue }
                }
                avisos.append(Aviso(
                    id: Aviso.id(momento, dia),
                    tipo: .momento,
                    titulo: Self.titulo(momento),
                    texto: Self.texto(quedan.map(\.nombre)),
                    fecha: fecha,
                    datos: [Aviso.Dato.dia: dia.clave, Aviso.Dato.momento: momento.rawValue]
                ))
            }
        }
        avisos += Self.deLaSemana(actividades, ajustes, hoy: hoy, ahora: ahora)
        self.avisos = Array(avisos.sorted { $0.fecha < $1.fecha }.prefix(Self.maximo))
    }

    /// El domingo se cuenta la semana que termina; cualquier otro día, la anterior.
    /// Solo la que ya tiene algo: de las que vienen aún no se sabe nada, y sin nada marcado no llega.
    private static func deLaSemana(_ actividades: [Actividad], _ ajustes: AjustesDeAvisos, hoy: Dia, ahora: Date) -> [Aviso] {
        guard ajustes.resumen.prendido else { return [] }
        return (0..<14).compactMap { d in
            let dia = hoy.sumando(d), lunes = ajustes.resumen.dia == .domingo ? dia.lunes : dia.lunes.sumando(-7)
            let fecha = dia.fecha(hora: ajustes.resumen.hora.hora, minuto: ajustes.resumen.hora.minuto)
            guard dia.diaDeSemana == ajustes.resumen.dia, lunes <= hoy, fecha > ahora, dia.clave != ajustes.silenciado else { return nil }
            // Contada como si ya fuera ese día: si antes se marca algo más, el plan se rehace.
            let semana = Semana(actividades, lunes: lunes, hoy: dia)
            guard semana.cuenta.hechas > 0 else { return nil }
            return Aviso(
                id: Aviso.id(semana: lunes), tipo: .semana, titulo: Semana.titulo, texto: semana.textoDelAviso, fecha: fecha,
                datos: [Aviso.Dato.semana: lunes.clave]
            )
        }
    }

    /// «Tu noche»
    static func titulo(_ momento: Momento) -> String { String(localized: "Tu \(momento.nombre.conMinuscula)") }

    /// «Faltan 3: preparar la ropa, lavarme los dientes y leer.»
    static func texto(_ faltan: [String]) -> String {
        guard !faltan.isEmpty else { return Lista.estado(faltan: 0) }
        var nombres = faltan.map(\.conMinuscula)
        if nombres.count > 4 { nombres = nombres.prefix(3) + [String(localized: "\(nombres.count - 3) más")] }
        return String(localized: "Faltan \(faltan.count): \(nombres.enLista).")
    }
}

/// Una actividad que avisa un rato después de marcar aquella en la que se apoya.
struct Espera {
    let actividad: Actividad
    let ancla: Actividad
    let fecha: Date

    /// Las que aún no llegan a su hora.
    static func pendientes(_ actividades: [Actividad], dia: Dia, ahora: Date) -> [Espera] {
        actividades.compactMap { actividad in
            guard let minutos = actividad.espera, minutos > 0, let id = actividad.despuesDe,
                  let ancla = actividades.first(where: { $0.id == id }),
                  let cuando = ancla.marcas.first(where: { $0.dia == dia.clave && $0.completa })?.cuando
            else { return nil }
            let fecha = cuando.addingTimeInterval(TimeInterval(minutos * 60))
            // Si el día termina antes, ya no viene al caso.
            guard fecha > ahora, Dia(fecha: fecha) == dia, actividad.toca(dia), !actividad.hecha(dia) else { return nil }
            return Espera(actividad: actividad, ancla: ancla, fecha: fecha)
        }
    }

    /// «1 h 30 min»
    static func tiempo(_ minutos: Int) -> String {
        [minutos >= 60 ? "\(minutos / 60) h" : nil, minutos % 60 > 0 ? "\(minutos % 60) min" : nil]
            .compactMap(\.self).joined(separator: " ")
    }

    /// «a las 8:40», «a la 1:05». Lejos de ese momento hace falta decir también «p.m.».
    static func aLas(_ fecha: Date, _ local: Locale = .current, completa: Bool = false) -> String {
        var formato = Date.FormatStyle(locale: local)
            .hour(.defaultDigits(amPM: completa ? .abbreviated : .omitted)).minute(.twoDigits)
        formato.calendar = .sereno
        formato.timeZone = Calendar.sereno.timeZone
        let texto = fecha.formatted(formato)
        return texto.hasPrefix("1:") ? String(localized: "a la \(texto)") : String(localized: "a las \(texto)")
    }
}
