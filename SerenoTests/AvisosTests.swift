import Foundation
import SwiftData
import Testing
@testable import Sereno

private func fecha(_ dia: Int, _ hora: Int, _ minuto: Int = 0) -> Date {
    Calendar.sereno.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: hora, minute: minuto))!
}

@MainActor
struct AvisosTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    private let hoy = Dia(clave: "2026-12-22")

    init() throws {
        contenedor = try ModelContainer(
            for: Actividad.self, Marca.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        diario = Diario(contexto: contenedor.mainContext)
        try diario.sembrarSiVacio(hoy: hoy)
    }

    private var todas: [Actividad] { get throws { try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()) } }

    private func una(_ nombre: String, _ momento: Momento = .manana) throws -> Actividad {
        try #require(try todas.first { $0.nombre == nombre && $0.momento == momento })
    }

    private func ajustes(_ prendidos: Set<Momento>) -> AjustesDeAvisos {
        var a = AjustesDeAvisos()
        a.prendidos = prendidos
        return a
    }

    private func plan(_ ajustes: AjustesDeAvisos, _ ahora: Date) throws -> PlanDeAvisos {
        PlanDeAvisos(try todas, ajustes: ajustes, ahora: ahora)
    }

    @Test func apagadosDeInicioNoAvisanNada() throws {
        #expect(try plan(AjustesDeAvisos(), fecha(22, 8)).avisos.isEmpty)
    }

    @Test func diceLoQueFalta() throws {
        try diario.marcar(una("Cenar", .noche), hecha: true, en: hoy, ahora: fecha(22, 20))
        let primero = try #require(try plan(ajustes([.noche]), fecha(22, 20, 30)).avisos.first)
        #expect(primero.titulo == "Tu noche")
        #expect(primero.texto == "Faltan 3: preparar la ropa, lavarme los dientes y leer.")
        #expect(primero.fecha == fecha(22, 21))
        #expect(primero.id == Aviso.id(.noche, hoy))
    }

    @Test func textos() {
        #expect(PlanDeAvisos.texto(["Leer"]) == "Falta 1: leer.")
        #expect(PlanDeAvisos.texto(["A", "B", "C", "D", "E", "F"]) == "Faltan 6: a, b, c y 3 más.")
    }

    @Test func siYaPasoLaHoraSigueManana() throws {
        #expect(try plan(ajustes([.manana]), fecha(22, 9, 1)).avisos.first?.fecha == fecha(23, 9))
    }

    @Test func todoHechoSoloAvisaSiSePidio() throws {
        for actividad in try todas where actividad.momento == .noche {
            try diario.marcar(actividad, hecha: true, en: hoy, ahora: fecha(22, 20))
        }
        var a = ajustes([.noche])
        #expect(try plan(a, fecha(22, 20)).avisos.first?.fecha == fecha(23, 21))
        a.soloSiFalta = false
        #expect(try plan(a, fecha(22, 20)).avisos.first?.texto == "Todo hecho. No hay nada más que mirar aquí.")
    }

    @Test func hoyYaNoAvisarCallaSoloHoy() throws {
        let cama = try una("Tender la cama"), dientes = try una("Lavarme los dientes")
        try diario.cambiar(dientes, nombre: dientes.nombre, icono: nil, momento: .manana, dias: Set(DiaDeSemana.allCases), despuesDe: cama, espera: 60)
        try diario.marcar(cama, hecha: true, en: hoy, ahora: fecha(22, 7, 40))
        var a = ajustes([.manana, .noche])
        a.silenciado = hoy.clave
        let avisos = try plan(a, fecha(22, 8)).avisos
        #expect(avisos.allSatisfy { $0.fecha >= fecha(23, 4) } && !avisos.isEmpty)
    }

    @Test func noAvisaSiNoHayNadaQueToque() throws {
        for actividad in try todas where actividad.momento == .tarde { try diario.quitar(actividad) }
        try diario.agregar("Regar", momento: .tarde, frecuencia: .algunosDias([.viernes]), hoy: hoy)
        var a = ajustes([.tarde])
        a.soloSiFalta = false
        // El 22 es martes; el 25, viernes.
        #expect(try plan(a, fecha(22, 8)).avisos.prefix(2).map(\.fecha) == [fecha(25, 16), fecha(25, 16).addingTimeInterval(7 * 86400)])
    }

    @Test func nuncaPasaDeLosQueCabenEnElIPhone() throws {
        let avisos = try plan(ajustes(Set(Momento.allCases)), fecha(22, 5)).avisos
        #expect(avisos.count == PlanDeAvisos.maximo)
        #expect(Set(avisos.map(\.id)).count == avisos.count)
    }

    @Test func unaHoraDeMadrugadaEsDeLaMismaNoche() throws {
        #expect(hoy.fecha(hora: 1, minuto: 30) == fecha(23, 1, 30))
        #expect(hoy.fecha(hora: 4, minuto: 0) == fecha(22, 4))
        var a = ajustes([.noche])
        a.horas[.noche] = .init(hora: 0, minuto: 30)
        #expect(try plan(a, fecha(22, 22)).avisos.first?.id == Aviso.id(.noche, hoy))
    }

    // MARK: - Un rato después

    private func conEspera(_ minutos: Int) throws -> (cama: Actividad, dientes: Actividad) {
        let cama = try una("Tender la cama"), dientes = try una("Lavarme los dientes")
        try diario.cambiar(
            dientes, nombre: dientes.nombre, icono: nil, momento: .manana,
            dias: Set(DiaDeSemana.allCases), despuesDe: cama, espera: minutos
        )
        return (cama, dientes)
    }

    @Test func avisaUnRatoDespuesDeMarcarLaOtra() throws {
        let (cama, dientes) = try conEspera(60)
        #expect(try plan(AjustesDeAvisos(), fecha(22, 7)).avisos.isEmpty)
        try diario.marcar(cama, hecha: true, en: hoy, ahora: fecha(22, 7, 40))
        let aviso = try #require(try plan(AjustesDeAvisos(), fecha(22, 7, 41)).avisos.first)
        #expect(aviso.fecha == fecha(22, 8, 40))
        #expect(aviso.titulo == "Lavarme los dientes")
        #expect(aviso.texto == "Pasó 1 h desde Tender la cama.")
        #expect(aviso.datos[Aviso.Dato.actividad] == dientes.id.uuidString)
        #expect(try plan(AjustesDeAvisos(), fecha(22, 8, 41)).avisos.isEmpty)
    }

    @Test func seCancelaSiYaSeHizoOSeDesmarcaLaOtra() throws {
        let (cama, dientes) = try conEspera(60)
        try diario.marcar(cama, hecha: true, en: hoy, ahora: fecha(22, 7, 40))
        try diario.marcar(dientes, hecha: true, en: hoy, ahora: fecha(22, 8))
        #expect(try plan(AjustesDeAvisos(), fecha(22, 8)).avisos.isEmpty)
        try diario.marcar(dientes, hecha: false, en: hoy)
        #expect(try plan(AjustesDeAvisos(), fecha(22, 8)).avisos.count == 1)
        try diario.marcar(cama, hecha: false, en: hoy)
        #expect(try plan(AjustesDeAvisos(), fecha(22, 8)).avisos.isEmpty)
    }

    @Test func corregirAyerNoAvisa() throws {
        let (cama, _) = try conEspera(60)
        try diario.marcar(cama, hecha: true, en: hoy.sumando(-1), ahora: fecha(22, 8))
        #expect(cama.marcas.first?.cuando == nil)
        #expect(try plan(AjustesDeAvisos(), fecha(22, 8)).avisos.isEmpty)
    }

    @Test func noCruzaAlDiaSiguiente() throws {
        let (cama, _) = try conEspera(120)
        try diario.marcar(cama, hecha: true, en: hoy, ahora: fecha(23, 3))
        #expect(try plan(AjustesDeAvisos(), fecha(23, 3)).avisos.isEmpty)
    }

    @Test func sinAnclaNoHayEspera() throws {
        let (cama, dientes) = try conEspera(90)
        #expect(dientes.descripcion(ancla: cama) == "Por la mañana, 1 h 30 min después de tender la cama")
        try diario.quitar(cama)
        #expect(dientes.espera == nil && dientes.despuesDe == nil)
        #expect(try diario.agregar("Sola", momento: .tarde, frecuencia: .diario, espera: 30, hoy: hoy).espera == nil)
    }

    @Test func lasHorasSeDicenBien() {
        let mx = Locale(identifier: "es_MX"), es = Locale(identifier: "es_ES")
        #expect(Espera.aLas(fecha(22, 13, 5), mx) == "a la 1:05")
        #expect(Espera.aLas(fecha(22, 8, 40), mx) == "a las 8:40")
        #expect(Espera.aLas(fecha(22, 13, 5), es) == "a las 13:05")
        // Según la versión de iOS sale «pm» o «p.m.», y el espacio también cambia.
        #expect(Espera.aLas(fecha(22, 22, 40), mx, completa: true).wholeMatch(of: /a las 10:40\sp\.?\s?m\.?/) != nil)
        #expect(Espera.aLas(fecha(22, 22, 40), es, completa: true) == "a las 22:40")
        #expect(Espera.tiempo(30) == "30 min" && Espera.tiempo(120) == "2 h")
    }

    @Test func soloQuedanLosAvisosQueSiguenSiendoCiertos() throws {
        let (cama, dientes) = try conEspera(60)
        for a in try todas where a.momento == .noche { try diario.marcar(a, hecha: true, en: hoy, ahora: fecha(22, 21)) }
        let vigentes = try plan(AjustesDeAvisos(), fecha(22, 22)).vigentes
        #expect(vigentes.contains(Aviso.id(.manana, hoy)) && !vigentes.contains(Aviso.id(.noche, hoy)))
        #expect(!vigentes.contains(Aviso.id(.manana, hoy.sumando(-1))))
        #expect(vigentes.contains(Aviso.id(espera: dientes.id, hoy)))
        try diario.marcar(dientes, hecha: true, en: hoy, ahora: fecha(22, 22))
        #expect(try !plan(AjustesDeAvisos(), fecha(22, 22)).vigentes.contains(Aviso.id(espera: dientes.id, hoy)))
        _ = cama
    }

    @Test func losAjustesSeGuardanCompletos() throws {
        var a = ajustes([.manana, .noche])
        a.horas[.manana] = .init(hora: 7, minuto: 35)
        a.silenciado = hoy.clave
        #expect(try JSONDecoder().decode(AjustesDeAvisos.self, from: JSONEncoder().encode(a)) == a)
    }
}
