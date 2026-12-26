import Foundation
import SwiftData
import Testing
@testable import Sereno

struct EleccionTests {
    @Test func empiezaSinNadaElegido() {
        let eleccion = Eleccion()
        #expect(eleccion.cuantas == 0)
        #expect(eleccion.opciones(.tarde) == ["Comer", "Caminar 15 minutos", "Lavar los trastes", "Estirarme"])
    }

    @Test func guardaElOrdenEnQueSeOfrecen() {
        var eleccion = Eleccion()
        eleccion.alternar("Leer", en: .noche)
        eleccion.alternar("Lavarme los dientes", en: .noche)
        eleccion.alternar("Cenar", en: .noche)
        eleccion.alternar("Lavarme los dientes", en: .noche)
        #expect(eleccion.lista(.noche) == ["Cenar", "Leer"])
        // La misma actividad en otro momento es otra.
        #expect(!eleccion.incluye("Lavarme los dientes", en: .manana))
    }

    @Test func laEscritaQuedaElegidaYNoSeRepite() {
        var eleccion = Eleccion()
        eleccion.escribir("  Regar las plantas ", en: .tarde)
        eleccion.escribir("regar las plantas", en: .tarde)
        eleccion.escribir("comer", en: .tarde)
        eleccion.escribir("   ", en: .tarde)
        #expect(eleccion.lista(.tarde) == ["Comer", "Regar las plantas"])
        #expect(eleccion.opciones(.tarde).count == 5)
    }

    @Test func noOfreceLoQueYaEsta() {
        var eleccion = Eleccion(yaEstan: [.noche: ["leer", "Meditar"]])
        #expect(eleccion.opciones(.noche) == ["Cenar", "Preparar la ropa", "Lavarme los dientes"])
        eleccion.escribir("Meditar", en: .noche)
        #expect(eleccion.cuantas == 0)
        eleccion.alternar("Cenar", en: .noche)
        #expect(eleccion.completa(.noche) == ["leer", "Meditar", "Cenar"])
    }

    @Test(arguments: [(Momento.manana, Momento.tarde), (.tarde, .tarde), (.noche, .tarde)])
    func abreDondeHayAlgo(actual: Momento, esperado: Momento) {
        var eleccion = Eleccion()
        #expect(eleccion.inicio(desde: actual) == actual)
        eleccion.alternar("Comer", en: .tarde)
        #expect(eleccion.inicio(desde: actual) == esperado)
    }
}

@MainActor
struct EmpezarTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    private let hoy = Dia(clave: "2026-12-23")

    init() throws {
        contenedor = try Demostracion.vacio()
        diario = Diario(contexto: contenedor.mainContext)
    }

    private func nombres(_ momento: Momento) throws -> [String] {
        Lista(try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()), momento: momento, dia: hoy).todas.map(\.nombre)
    }

    @Test func guardaSoloLoElegido() throws {
        var eleccion = Eleccion()
        eleccion.alternar("Leer", en: .noche)
        eleccion.escribir("Meditar", en: .noche)
        eleccion.alternar("Desayunar", en: .manana)
        try diario.empezar(con: eleccion, hoy: hoy)
        #expect(try nombres(.manana) == ["Desayunar"])
        #expect(try nombres(.tarde).isEmpty)
        #expect(try nombres(.noche) == ["Leer", "Meditar"])
        #expect(try contenedor.mainContext.fetchCount(FetchDescriptor<Marca>()) == 0)
    }

    @Test func loNuevoVaDespuesDeLoQueHabia() throws {
        try diario.agregar("Meditar", momento: .noche, frecuencia: .diario, hoy: hoy)
        var eleccion = Eleccion(yaEstan: [.noche: ["Meditar"]])
        eleccion.alternar("Cenar", en: .noche)
        try diario.empezar(con: eleccion, hoy: hoy)
        #expect(try nombres(.noche) == ["Meditar", "Cenar"])
    }

    @Test func elPrimerDiaNoHayAyer() throws {
        let leer = try diario.agregar("Leer", momento: .noche, frecuencia: .diario, hoy: hoy)
        #expect(!leer.existia(antesDe: hoy))
        #expect(leer.existia(antesDe: hoy.sumando(1)))
        try diario.marcar(leer, hecha: true, en: hoy.sumando(-1))
        #expect(leer.existia(antesDe: hoy))
    }
}
