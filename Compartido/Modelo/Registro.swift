import Foundation

// Para contar meses de marcas, los días son números: así no se pasa por el calendario miles de veces.

extension Dia {
    /// Días desde el 1 de enero de 1970.
    var numeroDeDia: Int {
        let n = clave.utf8.map { Int($0) - 48 }
        let mes = n[5] * 10 + n[6], dia = n[8] * 10 + n[9]
        // El año empieza en marzo, para que el día extra de los bisiestos quede al final.
        let anio = n[0] * 1000 + n[1] * 100 + n[2] * 10 + n[3] - (mes <= 2 ? 1 : 0)
        let siglos = anio / 400, delSiglo = anio - siglos * 400
        let delAnio = (153 * (mes + (mes > 2 ? -3 : 9)) + 2) / 5 + dia - 1
        return siglos * 146_097 + delSiglo * 365 + delSiglo / 4 - delSiglo / 100 + delAnio - 719_468
    }

    init(numeroDeDia: Int) {
        let f = FechaCivil(numeroDeDia)
        self.init(clave: String(format: "%04d-%02d-%02d", f.anio, f.mes, f.dia))
    }
}

/// El año, el mes y el día de un número de día.
struct FechaCivil: Equatable, Sendable {
    let anio, mes, dia: Int

    init(_ numeroDeDia: Int) {
        let z = numeroDeDia + 719_468
        let siglos = z / 146_097, resto = z - siglos * 146_097
        let delSiglo = (resto - resto / 1460 + resto / 36_524 - resto / 146_096) / 365
        let delAnio = resto - (365 * delSiglo + delSiglo / 4 - delSiglo / 100)
        let m = (5 * delAnio + 2) / 153
        dia = delAnio - (153 * m + 2) / 5 + 1
        mes = m < 10 ? m + 3 : m - 9
        anio = delSiglo + siglos * 400 + (mes <= 2 ? 1 : 0)
    }

    private static let meses = Calendar.enIdioma.standaloneMonthSymbols
    /// «Dec 25», como en Estados Unidos, o «25 dic».
    static let mesPrimero = DateFormatter.dateFormat(fromTemplate: "MMMd", options: 0, locale: .sereno)?.hasPrefix("M") == true

    var nombreDelMes: String { Self.meses[mes - 1] }
    /// «dic»
    var mesCorto: String { String(nombreDelMes.prefix(3)) }
    /// «25 dic»
    var corta: String { Self.mesPrimero ? "\(mesCorto) \(dia)" : "\(dia) \(mesCorto)" }
    /// «25 dic 2026»
    var completa: String { Self.mesPrimero ? "\(corta), \(anio)" : "\(corta) \(anio)" }

    static func semana(_ numeroDeDia: Int) -> DiaDeSemana { DiaDeSemana(rawValue: (numeroDeDia + 3) % 7)! }
}

/// Lo que se hizo, de lo que tocaba.
struct Cuenta: Equatable, Sendable {
    var hechas = 0
    var tocaban = 0
    /// Lo de los días que quedaron a medias: 3 de 6 vasos valen medio día.
    var aMedias = 0.0

    /// «3 de 5»
    var texto: String { String(localized: "\(hechas) de \(tocaban)") }

    var parte: Double? { tocaban == 0 ? nil : (Double(hechas) + aMedias) / Double(tocaban) }

    /// El 100 y el 0 se guardan para cuando de verdad fue todo o nada.
    var porCiento: Int? {
        guard let parte else { return nil }
        if hechas == tocaban { return 100 }
        return parte == 0 ? 0 : min(max(Int((parte * 100).rounded()), 1), 99)
    }

    static func + (a: Cuenta, b: Cuenta) -> Cuenta {
        Cuenta(hechas: a.hechas + b.hechas, tocaban: a.tocaban + b.tocaban, aMedias: a.aMedias + b.aMedias)
    }
}

/// Un hábito listo para contar.
struct Registro: Identifiable, Equatable, Sendable {
    let id: UUID
    let nombre: String
    let objeto: String
    let momento: Momento
    let todoElDia: Bool
    /// El primer día que cuenta.
    let inicio: Int
    /// Desde cuándo toca. Lo de antes, si se marcó, suma; si no, no faltó.
    let creada: Int
    let hechos: Set<Int>
    /// Qué parte se hizo los días que quedaron a medias.
    let partes: [Int: Double]
    /// Los días de la semana en que toca. Vacío si es de «3 veces por semana».
    let tocan: Set<Int>
    /// De las que son por semana, los días que faltaron para cumplirla.
    let faltaron: Set<Int>
    /// Hoy, si todavía se puede hacer pero no urge: la semana aún alcanza.
    let libre: Int?
    let pausas: [Range<Int>]
    /// «En pausa hasta el 29», si hoy lo está.
    let enPausa: String?
    /// La hora en que se marcó hoy.
    let marcadaHoy: Date?
    /// Una fecha con la hora a la que se suele marcar, si se repite.
    let horaHabitual: Date?

    var veces: Int { hechos.count }

    init(_ actividad: Actividad, hoy: Dia) {
        id = actividad.id
        nombre = actividad.nombre
        objeto = actividad.objeto
        momento = actividad.momento
        todoElDia = actividad.todoElDia
        tocan = actividad.porSemana == nil ? Set(actividad.dias) : []
        var hechos = Set<Int>(), partes: [Int: Double] = [:], marcas: [(dia: Int, cuando: Date?)] = []
        for marca in actividad.marcas {
            let dia = Dia(clave: marca.dia).numeroDeDia
            if marca.completa { hechos.insert(dia) } else { partes[dia] = Double(marca.cuantas) / Double(marca.meta) }
            marcas.append((dia, marca.cuando))
        }
        let numeroDeHoy = hoy.numeroDeDia
        let creada = Dia(clave: actividad.creadaEl).numeroDeDia
        let pausas: [Range<Int>] = actividad.pausas.map {
            let desde = Dia(clave: $0.desde).numeroDeDia
            return desde..<max(desde, $0.vuelve.map { Dia(clave: $0).numeroDeDia } ?? .max)
        }
        let semanas = actividad.porSemana.map { Self.semanas($0, hechos: hechos, desde: creada, pausas: pausas, hoy: numeroDeHoy) }
        faltaron = semanas?.faltaron ?? []
        libre = semanas?.libre
        self.hechos = hechos
        self.partes = partes.filter { !hechos.contains($0.key) }
        self.creada = creada
        inicio = min(marcas.map(\.dia).min() ?? .max, creada)
        self.pausas = pausas
        enPausa = actividad.pausa(en: hoy).map { pausa in
            guard let vuelve = pausa.vuelve.map(Dia.init(clave:)) else { return String(localized: "En pausa") }
            // Lejos, el número del día solo no basta.
            return String(localized: "En pausa hasta el \(vuelve <= hoy.sumando(7) ? vuelve.cercano : vuelve.breve)")
        }
        marcadaHoy = marcas.first { $0.dia == numeroDeHoy }?.cuando
        horaHabitual = Self.horaHabitual(marcas.sorted { $0.dia > $1.dia }.prefix(30).compactMap(\.cuando))
    }

    func hecho(_ dia: Int) -> Bool { hechos.contains(dia) }

    func toca(_ dia: Int) -> Bool {
        faltaron.contains(dia) || dia >= creada && tocan.contains(FechaCivil.semana(dia).rawValue) && !pausas.contains { $0.contains(dia) }
    }

    func huella(_ dia: Int) -> Huella {
        hecho(dia) ? .hecha : partes[dia] != nil ? .aMedias : toca(dia) || dia == libre ? .pendiente : .descanso
    }

    /// Qué parte de ese día se hizo.
    func parte(_ dia: Int) -> Double { hecho(dia) ? 1 : partes[dia] ?? 0 }

    /// En «3 veces por semana» un día sin hacer solo cuenta como falta cuando ya no quedaban días para cumplir.
    /// Las semanas empezadas o con pausa piden en proporción.
    private static func semanas(
        _ veces: Int, hechos: Set<Int>, desde: Int, pausas: [Range<Int>], hoy: Int
    ) -> (faltaron: Set<Int>, libre: Int?) {
        var faltaron = Set<Int>(), libre: Int?
        var lunes = desde - FechaCivil.semana(desde).rawValue
        while lunes <= hoy {
            let semana = lunes..<(lunes + 7)
            let sePuede = semana.filter { dia in dia >= desde && !pausas.contains { $0.contains(dia) } }
            let pide = sePuede.count == 7 ? veces : veces * sePuede.count / 7
            var van = 0
            for dia in semana where dia <= hoy {
                if hechos.contains(dia) {
                    van += 1
                } else if sePuede.contains(dia) {
                    if van + sePuede.count(where: { $0 > dia }) < pide {
                        faltaron.insert(dia)
                    } else if dia == hoy, van < veces {
                        libre = dia
                    }
                }
            }
            lunes += 7
        }
        return (faltaron, libre)
    }

    /// Lo que se hizo un día que no tocaba también cuenta. Lo que falta de hoy, solo si se pide: aún hay tiempo.
    func cuenta(_ dias: ClosedRange<Int>, hoy: Int, conLoQueFaltaHoy: Bool) -> Cuenta {
        var cuenta = Cuenta()
        guard inicio <= dias.upperBound else { return cuenta }
        for dia in max(inicio, dias.lowerBound)...dias.upperBound {
            if hecho(dia) {
                cuenta.hechas += 1
                cuenta.tocaban += 1
            } else if dia != hoy || conLoQueFaltaHoy, partes[dia] != nil || toca(dia) {
                cuenta.aMedias += partes[dia] ?? 0
                cuenta.tocaban += 1
            }
        }
        return cuenta
    }

    /// La hora de en medio, redondeada a diez minutos. Solo si la mayoría de las veces cae cerca.
    static func horaHabitual(_ horas: [Date]) -> Date? {
        guard horas.count >= 3 else { return nil }
        let calendario = Calendar.sereno
        // Desde las 4:00, para que las 11:50 y las 12:10 de la noche queden juntas.
        let minutos = horas.map { hora -> Int in
            let p = calendario.dateComponents([.hour, .minute], from: hora)
            return (p.hour! * 60 + p.minute! - Dia.horaDeInicio * 60 + 1440) % 1440
        }.sorted()
        let medio = minutos[minutos.count / 2]
        guard minutos.count(where: { abs($0 - medio) <= 45 }) * 5 >= minutos.count * 3 else { return nil }
        let redondo = (medio + 5) / 10 * 10 + Dia.horaDeInicio * 60
        return calendario.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: redondo / 60 % 24, minute: redondo % 60))
    }
}

extension Actividad {
    /// Su dibujo en 3D. De noche, los cubiertos son la cena.
    var objeto: String {
        icono == .cubiertos && iconoElegido == nil && momento == .noche ? "objeto-cena" : icono.objeto
    }
}

extension Icono {
    var objeto: String { "objeto-\(rawValue)" }
}
