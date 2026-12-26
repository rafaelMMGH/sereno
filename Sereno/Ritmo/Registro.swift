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

    /// «3 de 5»
    var texto: String { String(localized: "\(hechas) de \(tocaban)") }

    var parte: Double? { tocaban == 0 ? nil : Double(hechas) / Double(tocaban) }

    /// El 100 y el 0 se guardan para cuando de verdad fue todo o nada.
    var porCiento: Int? {
        guard let parte else { return nil }
        if hechas == tocaban { return 100 }
        return hechas == 0 ? 0 : min(max(Int((parte * 100).rounded()), 1), 99)
    }

    static func + (a: Cuenta, b: Cuenta) -> Cuenta {
        Cuenta(hechas: a.hechas + b.hechas, tocaban: a.tocaban + b.tocaban)
    }
}

/// Un hábito listo para contar.
struct Registro: Identifiable, Equatable, Sendable {
    let id: UUID
    let nombre: String
    let objeto: String
    let momento: Momento
    /// El primer día que cuenta.
    let inicio: Int
    let hechos: Set<Int>
    let tocan: Set<Int>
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
        tocan = Set(actividad.dias)
        let marcas = actividad.marcas.map { (dia: Dia(clave: $0.dia).numeroDeDia, clave: $0.dia, cuando: $0.cuando) }
        hechos = Set(marcas.map(\.dia))
        inicio = min(hechos.min() ?? .max, Dia(clave: actividad.creadaEl).numeroDeDia)
        pausas = actividad.pausas.map {
            let desde = Dia(clave: $0.desde).numeroDeDia
            return desde..<max(desde, $0.vuelve.map { Dia(clave: $0).numeroDeDia } ?? .max)
        }
        enPausa = actividad.pausa(en: hoy).map { pausa in
            guard let vuelve = pausa.vuelve.map(Dia.init(clave:)) else { return String(localized: "En pausa") }
            // Lejos, el número del día solo no basta.
            return String(localized: "En pausa hasta el \(vuelve <= hoy.sumando(7) ? vuelve.cercano : vuelve.breve)")
        }
        marcadaHoy = marcas.first { $0.clave == hoy.clave }?.cuando
        horaHabitual = Self.horaHabitual(marcas.sorted { $0.dia > $1.dia }.prefix(30).compactMap(\.cuando))
    }

    func hecho(_ dia: Int) -> Bool { hechos.contains(dia) }

    func toca(_ dia: Int) -> Bool {
        dia >= inicio && tocan.contains(FechaCivil.semana(dia).rawValue) && !pausas.contains { $0.contains(dia) }
    }

    func huella(_ dia: Int) -> Huella {
        hecho(dia) ? .hecha : toca(dia) ? .pendiente : .descanso
    }

    /// Lo que se hizo un día que no tocaba también cuenta. Lo que falta de hoy, solo si se pide: aún hay tiempo.
    func cuenta(_ dias: ClosedRange<Int>, hoy: Int, conLoQueFaltaHoy: Bool) -> Cuenta {
        var cuenta = Cuenta()
        guard inicio <= dias.upperBound else { return cuenta }
        for dia in max(inicio, dias.lowerBound)...dias.upperBound {
            if hecho(dia) {
                cuenta.hechas += 1
                cuenta.tocaban += 1
            } else if dia != hoy || conLoQueFaltaHoy, toca(dia) {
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
