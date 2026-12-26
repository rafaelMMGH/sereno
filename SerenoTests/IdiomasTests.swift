import Foundation
import SwiftData
import Testing
@testable import Sereno

/// Las demás pruebas corren en español (lo fija el esquema). Aquí se cuida que el inglés esté completo.
struct IdiomasTests {
    private func textos(_ idioma: String, _ archivo: String) throws -> [String: Any] {
        let carpeta = try #require(Bundle.main.path(forResource: idioma, ofType: "lproj"))
        return NSDictionary(contentsOfFile: "\(carpeta)/Localizable.\(archivo)") as? [String: Any] ?? [:]
    }

    @Test func todoEstaEnLosDosIdiomas() throws {
        for archivo in ["strings", "stringsdict"] {
            let espanol = try textos("es", archivo), ingles = try textos("en", archivo)
            #expect(!espanol.isEmpty)
            #expect(Set(espanol.keys).symmetricDifference(ingles.keys).sorted() == [])
        }
    }

    @Test func lasSugeridasEnInglesTienenSuIcono() {
        let iconos: [(String, Icono)] = [
            ("Make the bed", .cama), ("Take a shower", .ducha), ("Have breakfast", .tazon), ("Brush my teeth", .cepillo),
            ("Drink water", .vaso), ("Have lunch", .cubiertos), ("Walk 15 minutes", .caminar), ("Do the dishes", .plato),
            ("Stretch", .estirar), ("Have dinner", .cubiertos), ("Lay out my clothes", .camisa), ("Read", .libro),
            ("Water the plants", .planta), ("Go to bed early", .luna), ("Take my vitamins", .pastilla), ("Call Mom", .telefono),
            ("Buy bread", .pan), ("Work out", .pesas), ("Get ready", .estrella), ("Go for a run", .caminar),
        ]
        for (nombre, icono) in iconos { #expect(Icono.sugerido(para: nombre) == icono, "\(nombre)") }
    }

    @Test func losPluralesCambianConElNumero() {
        #expect(String(localized: "Hiciste \(1) de \(1) cosas.") == "Hiciste 1 de 1 cosa.")
        #expect(String(localized: "Hiciste \(3) de \(5) cosas.") == "Hiciste 3 de 5 cosas.")
        #expect(PlanDeAvisos.texto(["Leer"]) == "Falta 1: leer.")
        #expect(PlanDeAvisos.texto(["Cenar", "Leer"]) == "Faltan 2: cenar y leer.")
    }
}

/// Se corren aparte, con `-testLanguage en -testRegion US -only-testing:SerenoTests/EnInglesTests`.
@MainActor
@Suite(.enabled(if: Idioma.actual == .ingles))
struct EnInglesTests {
    private let hoy = Dia(clave: "2026-12-24")
    // Si nadie guarda el contenedor, el contexto se queda sin datos.
    private let contenedor = try! Demostracion.vacio()
    private var contexto: ModelContext { contenedor.mainContext }

    @Test func fechas() {
        #expect(hoy.diaYMes == "December 24")
        #expect(hoy.breve == "Dec 24")
        #expect(hoy.corto == "Thursday, Dec 24")
        #expect(FechaCivil(hoy.numeroDeDia).completa == "Dec 24, 2026")
        #expect(DiaDeSemana.allCases.map(\.inicial) == ["M", "T", "W", "T", "F", "S", "S"])
        #expect(DiaDeSemana.lunes.nombre == "Monday")
        #expect(DiaDeSemana.lunes.plural == "Mondays")
    }

    @Test func frasesDeUnHabito() throws {
        let diario = Diario(contexto: contexto)
        let cepillo = try diario.agregar("Brush my teeth", momento: .noche, frecuencia: .diario, hoy: hoy)
        let leer = try diario.agregar("Read", momento: .noche, frecuencia: .algunosDias([.lunes, .martes, .miercoles, .jueves, .viernes]), hoy: hoy)
        leer.espera = 60
        #expect(leer.descripcion(ancla: cepillo) == "In the evening, 1 h after “Brush my teeth”. Every day except Saturdays and Sundays")
        #expect(leer.resumenDeVeces == "Not marked yet")
        try diario.marcar(leer, hecha: true, en: hoy)
        #expect(leer.resumenDeVeces == "1 time since December 24")
        #expect(leer.avisoAlQuitar == "It’s deleted along with the time you marked it, and can’t be recovered.")
        let pausa = leer.textoDePausa(Pausa(desde: hoy.clave, vuelve: hoy.sumando(4).clave), hoy: hoy)
        #expect(pausa.titulo == "Paused until Monday, Dec 28")
        #expect(pausa.detalle == "It returns to your evening on its own that day.")
    }

    @Test func avisos() {
        #expect(PlanDeAvisos.titulo(.noche) == "Your evening")
        #expect(PlanDeAvisos.texto(["Read"]) == "1 left: read.")
        #expect(PlanDeAvisos.texto(["Have dinner", "Brush my teeth", "Read"]) == "3 left: have dinner, brush my teeth, and read.")
        #expect(PlanDeAvisos.texto(["A", "B", "C", "D", "E"]) == "5 left: a, b, c, and 2 more.")
        #expect(Lista.estado(faltan: 0) == "All done. There’s nothing else to see here.")
        let una = hoy.fecha(hora: 13, minuto: 5)
        #expect(Espera.aLas(una, Locale(identifier: "en_US")) == "at 1:05")
    }

    @Test func ritmo() throws {
        let diario = Diario(contexto: contexto)
        for nombre in ["Read", "Stretch"] {
            let actividad = try diario.agregar(nombre, momento: .noche, frecuencia: .diario, hoy: hoy.sumando(-30))
            for i in 1...20 { try diario.marcar(actividad, hecha: true, en: hoy.sumando(-i)) }
        }
        let registros = try contexto.fetch(FetchDescriptor<Actividad>()).map { Registro($0, hoy: hoy) }
        let mes = Ritmo(registros, rango: .mes, hoy: hoy)
        #expect(mes.fechas == "Nov 27, 2026 – Dec 24, 2026")
        #expect(mes.columnas(registros).map(\.nombre) == ["Nov 27 to Dec 3", "Dec 4 to 10", "Dec 11 to 17", "Dec 18 to 24"])
        #expect(Ritmo(registros, rango: .dia, hoy: hoy).fechas == "Thursday, Dec 24, 2026")
        #expect(Ritmo(registros, rango: .dia, hoy: hoy).frase == "0 of 2 habits so far.")
        #expect(mes.destacados(registros).first?.nota == "Most consistent")
    }

    @Test func semana() throws {
        let diario = Diario(contexto: contexto)
        let leer = try diario.agregar("Read", momento: .noche, frecuencia: .diario, hoy: hoy.sumando(-30))
        let lunes = Dia(clave: "2026-12-14")
        for i in 0..<5 { try diario.marcar(leer, hecha: true, en: lunes.sumando(i)) }
        try diario.marcar(leer, hecha: true, en: lunes.sumando(-1))
        let semana = Semana([leer], lunes: lunes, hoy: hoy)
        #expect(semana.fechas == "December 14 to 20")
        #expect(semana.grande == "5 of 7")
        #expect(semana.debajo == "things done, 4 more than last week")
        #expect(semana.textoDelAviso == "You did 5 of 7 things. It was a steady week.")
        #expect(Semana([leer], lunes: lunes.sumando(-7), hoy: hoy).textoDelAviso == "You did 1 thing. What you missed doesn’t pile up.")
    }

    @Test func ideas() {
        func idea(_ cambio: Idea.Cambio) -> Idea { Idea(actividad: UUID(), nombre: "Read", objeto: "", momento: .tarde, hechas: 41, cambio: cambio) }
        let veces = Array(repeating: Idea.Vez(momento: .noche, hora: 20), count: 9) + Array(repeating: Idea.Vez(momento: .tarde, hora: 17), count: 3)
        let otra = idea(.momento(.noche, veces: veces))
        #expect(otra.titulo == "Move “Read” to the evening?")
        #expect(otra.detalle == "It’s in the afternoon, but 9 of your last 12 times were in the evening.")
        #expect(otra.puntos[1].texto == "Your 41 times and your progress stay the same.")
        #expect(idea(.veces(1, de: 6)).titulo == "Once a day for “Read”?")
        #expect(idea(.veces(4, de: 6)).titulo == "4 times a day for “Read”?")
        #expect(idea(.veces(4, de: 6)).detalle == "You aim for 6 and almost always reach 4. With 4, the day counts too.")
        #expect(idea(.porSemana(3, semanas: [])).titulo == "“Read”, 3 times a week?")
    }
}
