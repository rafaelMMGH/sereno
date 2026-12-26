import Foundation
import SwiftData
import Testing
@testable import Sereno

@MainActor
struct IdeasTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    /// Viernes.
    private let hoy = Dia(clave: "2026-12-25")

    init() throws {
        contenedor = try Demostracion.vacio()
        diario = Diario(contexto: contenedor.mainContext)
    }

    private var todas: [Actividad] { get throws { try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()) } }

    private func habito(_ nombre: String, _ momento: Momento? = .noche, veces: Int = 1, desde: Int = 60) throws -> Actividad {
        try diario.agregar(nombre, momento: momento, frecuencia: .diario, vecesAlDia: veces, hoy: hoy.sumando(-desde))
    }

    /// Marca hace `d` días, a esa hora.
    private func marcar(_ a: Actividad, _ d: Int, _ hora: Double, cuantas: Int? = nil) throws {
        let dia = hoy.sumando(-d)
        try diario.anotar(a, cuantas: cuantas ?? a.meta(dia), en: dia, ahora: dia.fecha(hora: Int(hora), minuto: Int((hora * 60).rounded()) % 60))
    }

    private func idea(_ clase: Idea.Clase) throws -> Idea? { BuscadorDeIdeas(try todas, hoy: hoy).primera { $0.clase == clase } }

    /// Doce veces: las primeras `noche` de noche y las demás de tarde.
    private func caminar(noche: Int) throws -> Actividad {
        let a = try habito("Caminar", .tarde)
        for d in 1...12 { try marcar(a, d, d <= noche ? 20 : 16) }
        return a
    }

    // MARK: Cuándo sale cada una

    @Test func otroMomento() throws {
        let a = try caminar(noche: 9)
        let i = try #require(try idea(.momento))
        #expect(i.actividad == a.id)
        #expect(i.titulo == "¿Pasar «Caminar» a la noche?")
        #expect(i.detalle == "Está en la tarde, pero 9 de tus últimas 12 veces la hiciste en la noche.")
        #expect(i.datos.map(\.numero) == [9, 3])
    }

    @Test func conMenosDeNueveNoSale() throws {
        _ = try caminar(noche: 8)
        #expect(try idea(.momento) == nil)
    }

    /// Marcar todo junto antes de dormir no dice cuándo se hizo.
    @Test func ponerseAlDiaNoCuenta() throws {
        for (i, nombre) in ["Uno", "Dos", "Tres"].enumerated() {
            let a = try habito(nombre, .tarde)
            for d in 1...14 { try marcar(a, d, 22 + Double(i) / 60) }
        }
        #expect(try idea(.momento) == nil)
        #expect(try idea(.despues) == nil)
    }

    @Test func loCorregidoOtroDiaNoCuenta() throws {
        let a = try habito("Caminar", .tarde)
        for d in 1...14 { try diario.marcar(a, hecha: true, en: hoy.sumando(-d), ahora: hoy.fecha(hora: 21, minuto: 0)) }
        #expect(try idea(.momento) == nil)
    }

    @Test func laMadrugadaEsDeLaNocheAnterior() {
        #expect(BuscadorDeIdeas.hora(hoy.fecha(hora: 1, minuto: 30)) == 25.5)
        #expect(BuscadorDeIdeas.hora(hoy.fecha(hora: 13, minuto: 30)) == 13.5)
    }

    @Test func menosVeces() throws {
        let a = try habito("Tomar agua", nil, veces: 6)
        for d in 1...14 { try marcar(a, d, 12, cuantas: [4, 5, 4, 6, 4, 3, 5][d % 7]) }
        let i = try #require(try idea(.veces))
        #expect(i.titulo == "¿4 veces al día en «Tomar agua»?")
        #expect(i.no == "Seguir con 6")
    }

    @Test func siCasiSiempreLlegaNoSePideMenos() throws {
        let a = try habito("Tomar agua", nil, veces: 6)
        for d in 1...14 { try marcar(a, d, 12, cuantas: d % 2 == 0 ? 6 : 4) }
        #expect(try idea(.veces) == nil)
    }

    @Test func unosDiasPorSemana() throws {
        let a = try habito("Ejercicio")
        // Tres por semana, en días distintos, las cuatro semanas completas.
        for (s, dias) in [[0, 2, 4], [1, 3, 5], [0, 3, 6], [2, 4, 5]].enumerated() {
            for d in dias { try diario.marcar(a, hecha: true, en: hoy.lunes.sumando(-28 + s * 7 + d)) }
        }
        let i = try #require(try idea(.porSemana))
        #expect(i.titulo == "¿«Ejercicio», 3 veces por semana?")
        guard case .porSemana(3, let semanas) = i.cambio else { Issue.record("no son 3"); return }
        #expect(semanas.map { $0.count(where: \.self) } == [3, 3, 3, 3])
    }

    /// Siempre lunes, miércoles y viernes: también son tres por semana.
    @Test func siempreLosMismosDias() throws {
        let a = try habito("Ejercicio")
        for s in 0..<4 { for d in [0, 2, 4] { try diario.marcar(a, hecha: true, en: hoy.lunes.sumando(-28 + s * 7 + d)) } }
        #expect(try idea(.porSemana)?.si == "Cambiar a 3")
    }

    @Test func despuesDeOtra() throws {
        let cepillo = try habito("Cepillarme")
        _ = try habito("Cenar")
        let leer = try habito("Leer")
        for d in 1...14 {
            try marcar(cepillo, d, 21)
            try marcar(leer, d, d <= 11 ? 21.15 : 23)
        }
        let i = try #require(try idea(.despues))
        #expect(i.actividad == leer.id)
        guard case .despues(let otra, _, _, 11, 14) = i.cambio else { Issue.record("\(i.cambio)"); return }
        #expect(otra == cepillo.id)
    }

    @Test func siYaVaDespuesNoSePropone() throws {
        let cepillo = try habito("Cepillarme"), leer = try habito("Leer")
        for d in 1...14 {
            try marcar(cepillo, d, 21)
            try marcar(leer, d, 21.15)
        }
        #expect(try idea(.despues) == nil)
    }

    @Test func pausar() throws {
        let ropa = try habito("Preparar la ropa"), leer = try habito("Leer")
        for d in 24...30 { try marcar(ropa, d, 21) }
        for d in 1...8 { try marcar(leer, d, 21) }
        // Con pocos días de uso no se sabe si se dejó el hábito o la app.
        #expect(try idea(.pausar) == nil)
        for d in 9...12 { try marcar(leer, d, 21) }
        #expect(try idea(.pausar)?.actividad == ropa.id)
        #expect(try idea(.pausar)?.titulo == "¿Pausar «Preparar la ropa»?")
        try diario.pausar(ropa, hoy: hoy, vuelve: nil)
        #expect(try idea(.pausar) == nil)
    }

    @Test func algoNuevo() throws {
        let cama = try habito("Tender la cama", .manana, desde: 100)
        for d in 1...70 { try diario.marcar(cama, hecha: true, en: hoy.sumando(-d)) }
        #expect(try idea(.nueva)?.titulo == "«Tender la cama» ya es tuyo")
        _ = try habito("Otra", desde: 5)
        #expect(try idea(.nueva) == nil)
    }

    @Test func sinHistorialNoHayIdeas() throws {
        try diario.sembrarSiVacio(hoy: hoy)
        #expect(BuscadorDeIdeas(try todas, hoy: hoy).primera { _ in true } == nil)
    }

    // MARK: Responder

    @Test func aceptarYDeshacer() throws {
        let a = try caminar(noche: 9), s = Sugerencias(lugar: nil), antes = try diario.formas()
        let i = try #require(s.siguiente(try todas, hoy: hoy))
        try s.aceptar(i, diario, try todas, hoy: hoy)
        #expect(a.momento == .noche && a.veces == 12)
        #expect(s.siguiente(try todas, hoy: hoy) == nil)
        #expect(s.respuesta?.idea.listo.titulo == "Ahora está en la noche")
        try s.deshacer(diario, try todas, hoy: hoy)
        #expect(try diario.formas() == antes)
        #expect(s.respuesta == nil)
        #expect(s.siguiente(try todas, hoy: hoy) == i)
    }

    @Test func alPedirMenosHoyTambienCuentaYSePuedeDeshacer() throws {
        let a = try habito("Tomar agua", nil, veces: 6), s = Sugerencias(lugar: nil)
        for d in 1...14 { try marcar(a, d, 12, cuantas: 4) }
        try marcar(a, 0, 12, cuantas: 5)
        let i = try #require(s.siguiente(try todas, hoy: hoy))
        try s.aceptar(i, diario, try todas, hoy: hoy)
        #expect(a.vecesAlDia == 4 && a.hecha(hoy) && !a.hecha(hoy.sumando(-1)))
        try s.deshacer(diario, try todas, hoy: hoy)
        #expect(a.vecesAlDia == 6 && a.cuenta(hoy) == 5 && !a.hecha(hoy))
    }

    @Test func deshacerNoPisaUnCambioPosterior() throws {
        let a = try caminar(noche: 9), s = Sugerencias(lugar: nil)
        try s.aceptar(#require(s.siguiente(try todas, hoy: hoy)), diario, try todas, hoy: hoy)
        try diario.pausar(a, hoy: hoy, vuelve: nil)
        try s.deshacer(diario, try todas, hoy: hoy)
        #expect(a.momento == .noche && a.pausas.count == 1)
    }

    @Test func laRechazadaNoVuelveYLaSiguienteEspera() throws {
        _ = try caminar(noche: 9)
        let agua = try habito("Tomar agua", nil, veces: 6), s = Sugerencias(lugar: nil)
        for d in 1...14 { try marcar(agua, d, 12, cuantas: 4) }
        let primera = try #require(s.siguiente(try todas, hoy: hoy))
        #expect(primera.clase == .momento)
        s.rechazar(primera, hoy: hoy)
        #expect(s.siguiente(try todas, hoy: hoy) == nil)
        #expect(s.siguiente(try todas, hoy: hoy.sumando(6)) == nil)
        #expect(s.siguiente(try todas, hoy: hoy.sumando(7)).map { $0.id != primera.id } ?? true)
        try s.deshacer(diario, try todas, hoy: hoy)
        #expect(s.siguiente(try todas, hoy: hoy) == primera)
    }

    @Test func apagadasNoSaleNingunaYSeRecuerda() throws {
        _ = try caminar(noche: 9)
        let lugar = try #require(UserDefaults(suiteName: "pruebas.sugerencias"))
        lugar.removePersistentDomain(forName: "pruebas.sugerencias")
        defer { lugar.removePersistentDomain(forName: "pruebas.sugerencias") }
        let s = Sugerencias(lugar: lugar)
        #expect(s.prendidas)
        s.apagarDesdeUnaIdea()
        #expect(s.recienApagadas)
        #expect(s.siguiente(try todas, hoy: hoy) == nil)
        #expect(!Sugerencias(lugar: lugar).prendidas)
        s.prendidas = true
        #expect(s.siguiente(try todas, hoy: hoy) != nil)
    }

    @Test func cadaEjemploEnseñaSuIdea() throws {
        for clase in [Idea.Clase.momento, .veces, .porSemana, .despues, .pausar, .nueva] {
            let contenedor = try Demostracion.contenedor(idea: clase)
            let actividades = try contenedor.mainContext.fetch(FetchDescriptor<Actividad>())
            let i = try #require(BuscadorDeIdeas(actividades, hoy: .hoy()).primera { _ in true }, "\(clase)")
            #expect(i.clase == clase)
            let s = Sugerencias(lugar: nil), diario = Diario(contexto: contenedor.mainContext), antes = try diario.formas()
            try s.aceptar(i, diario, actividades, hoy: .hoy())
            #expect((try diario.formas() == antes) == (clase == .nueva))
            try s.deshacer(diario, actividades, hoy: .hoy())
            #expect(try diario.formas() == antes, "\(clase)")
        }
    }
}
