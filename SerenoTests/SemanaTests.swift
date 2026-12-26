import Foundation
import SwiftData
import Testing
@testable import Sereno

@MainActor
struct SemanaTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    /// Viernes.
    private let hoy = Dia(clave: "2026-12-25")
    private let lunes = Dia(clave: "2026-12-14")

    init() throws {
        contenedor = try Demostracion.vacio()
        diario = Diario(contexto: contenedor.mainContext)
    }

    /// Un hábito de hace un mes, con lo hecho desde el lunes 7: el octavo es el lunes 14.
    @discardableResult
    private func habito(_ marcas: String, _ nombre: String, _ frecuencia: Frecuencia = .diario, desde: Int = 30) throws -> Actividad {
        let a = try diario.agregar(nombre, momento: .noche, frecuencia: frecuencia, hoy: hoy.sumando(-desde))
        for (i, c) in marcas.enumerated() where c == "1" { try diario.marcar(a, hecha: true, en: lunes.sumando(i - 7)) }
        return a
    }

    private var todas: [Actividad] { get throws { try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()) } }
    private func semana(_ lunes: Dia? = nil) throws -> Semana { Semana(try todas, lunes: lunes ?? self.lunes, hoy: hoy) }

    @Test func cualTocaVer() {
        func ver(_ dia: Int, _ hora: Int) -> String {
            let dia = Dia(clave: "2026-12-\(dia)")
            return Semana.lunesPorVer(dia, ahora: dia.fecha(hora: hora, minuto: 0)).clave
        }
        #expect(ver(25, 10) == "2026-12-14")
        #expect(ver(21, 9) == "2026-12-14")
        #expect(ver(27, 10) == "2026-12-14")
        #expect(ver(27, 20) == "2026-12-21")
    }

    @Test func cuentaDeLunesADomingo() throws {
        try habito("1111100" + "1111111" + "1111", "Leer")
        try habito("1110000" + "1001100", "Caminar")
        let s = try semana()
        #expect(s.cuenta == Cuenta(hechas: 10, tocaban: 14))
        #expect(s.dias.map(\.hechas) == [2, 1, 1, 2, 2, 1, 1])
        #expect(s.mas == 2)
        #expect(s.fechas == "Del 14 al 20 de diciembre")
        #expect(s.debajo == "cosas hechas, 2 más que la anterior")
        #expect(s.textoDelAviso == "Hiciste 10 de 14 cosas. Fue una semana pareja.")
        #expect(s.mejores.first?.nota == "Todos los días")
        #expect(s.termino)
    }

    @Test func elMejorDia() throws {
        try habito("0000000" + "1110111", "Leer")
        try habito("0000000" + "1000100", "Caminar")
        #expect(try semana().frase == "El lunes y el viernes fueron tus mejores días.")
        try habito("0000000" + "1111011", "Cenar")
        #expect(try semana().frase == "El lunes fue tu mejor día.")
    }

    /// El domingo a media tarde, lo que falta no resta, pero tampoco hace de ese día el mejor.
    @Test func elDomingoAMedias() throws {
        for nombre in ["Leer", "Caminar"] { try habito("0000000" + "1011110", nombre) }
        let domingo = lunes.sumando(6)
        try diario.marcar(todas[0], hecha: true, en: domingo)
        let s = Semana(try todas, lunes: lunes, hoy: domingo)
        #expect(s.cuenta == Cuenta(hechas: 11, tocaban: 13))
        #expect(s.dias[6] == Cuenta(hechas: 1, tocaban: 2))
        #expect(!s.mejoresDias.contains(.domingo) && !s.termino)
        try diario.marcar(todas[0], hecha: true, en: lunes.sumando(1))
        try diario.marcar(todas[1], hecha: true, en: lunes.sumando(1))
        #expect(Semana(try todas, lunes: lunes, hoy: domingo).frase == "Fue una semana pareja.")
    }

    /// Lo que bajó no se dice, y la primera semana no se compara con nada.
    @Test func soloDiceSiSubio() throws {
        try habito("1111111" + "1111100", "Leer")
        #expect(try semana().mas == 0)
        #expect(try semana().debajo == "cosas hechas")
    }

    @Test func laPrimeraSemanaNoSeCompara() throws {
        try habito("0000000" + "1111100", "Leer", desde: 11)
        #expect(try semana().mas == 0)
        #expect(try semana().mejores.first?.nota == "Tu más constante")
    }

    @Test func unaSemanaTranquilaNoDiceCuantasFaltaron() throws {
        try habito("1111111" + "1000000", "Leer")
        try habito("1111111" + "0000000", "Caminar")
        let s = try semana()
        #expect(s.floja)
        #expect(s.grande == "1 cosa")
        #expect(s.frase == "Lo que faltó no se acumula. Esta semana empieza limpia.")
        #expect(s.textoDelAviso == "Hiciste 1 cosa. Lo que faltó no se acumula.")
        #expect(s.mejores.map(\.registro.nombre) == ["Leer"])
    }

    @Test func entreDosMeses() throws {
        #expect(Semana([Registro](), lunes: Dia(clave: "2026-12-28"), hoy: hoy).fechas == "Del 28 de dic al 3 de ene")
        #expect(try semana().cuenta == Cuenta())
        #expect(try semana().mejoresDias.isEmpty)
    }

    // MARK: Aviso

    private var ajustes: AjustesDeAvisos {
        var a = AjustesDeAvisos()
        a.resumen.prendido = true
        return a
    }

    private func plan(_ ajustes: AjustesDeAvisos, _ dia: Int, _ hora: Int) throws -> PlanDeAvisos {
        PlanDeAvisos(try todas, ajustes: ajustes, ahora: Dia(clave: "2026-12-\(dia)").fecha(hora: hora, minuto: 0))
    }

    @Test func vieneApagado() throws {
        try habito("1111111" + "1111111" + "1111", "Leer")
        #expect(try plan(AjustesDeAvisos(), 25, 10).avisos.isEmpty)
    }

    @Test func llegaElDomingoConLaSemanaQueTermina() throws {
        try habito("0000000" + "0000000" + "1111", "Leer")
        let avisos = try plan(ajustes, 25, 10).avisos
        #expect(avisos.count == 1)
        let uno = try #require(avisos.first)
        #expect(uno.fecha == Dia(clave: "2026-12-27").fecha(hora: 20, minuto: 0))
        #expect(uno.tipo == .semana)
        #expect(uno.datos[Aviso.Dato.semana] == "2026-12-21")
        #expect(uno.titulo == "Tu semana")
    }

    @Test func otroDiaCuentaLaAnterior() throws {
        try habito("0000000" + "1111111" + "1111", "Leer")
        var a = ajustes
        a.resumen.dia = .sabado
        a.resumen.hora = .init(hora: 9, minuto: 30)
        let avisos = try plan(a, 25, 10).avisos
        #expect(avisos.map { $0.datos[Aviso.Dato.semana] } == ["2026-12-14", "2026-12-21"])
        #expect(avisos.first?.fecha == Dia(clave: "2026-12-26").fecha(hora: 9, minuto: 30))
        #expect(avisos.first?.texto == "Hiciste 7 de 7 cosas. Hiciste todo lo que tocaba.")
    }

    @Test func sinNadaMarcadoNoLlega() throws {
        try habito("1111111" + "0000000" + "0000", "Leer")
        #expect(try plan(ajustes, 25, 10).avisos.isEmpty)
    }

    @Test func elQueLlegoSeQuedaALaVista() throws {
        #expect(try plan(ajustes, 27, 9).vigentes.isSuperset(of: ["semana.2026-12-21", "semana.2026-12-14"]))
        #expect(try plan(ajustes, 28, 10).vigentes.contains("semana.2026-12-21"))
        #expect(try !plan(ajustes, 28, 10).vigentes.contains("semana.2026-12-14"))
    }

    /// Quien ya tenía avisos no los pierde al actualizar.
    @Test func losAjustesDeAntesSeSiguenLeyendo() throws {
        var de = AjustesDeAvisos()
        de.prendidos = [.noche]
        let datos = try JSONEncoder().encode(de)
        #expect(!String(decoding: datos, as: UTF8.self).contains("esumen"))
        var leidos = try JSONDecoder().decode(AjustesDeAvisos.self, from: datos)
        #expect(leidos.prendidos == [.noche] && !leidos.resumen.prendido)
        leidos.resumen.dia = .lunes
        #expect(try JSONDecoder().decode(AjustesDeAvisos.self, from: JSONEncoder().encode(leidos)) == leidos)
    }

    @Test func elEnlaceVaYVuelve() throws {
        #expect(Enlace(Enlace.semana(lunes).url) == .semana(lunes))
        #expect(try Enlace(#require(URL(string: "sereno://semana/2026-12-16"))) == .semana(lunes))
        for malo in ["hola", "2026-13-40", ""] { #expect(try Enlace(#require(URL(string: "sereno://semana/\(malo)"))) == nil) }
    }
}
