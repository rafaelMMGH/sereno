import Foundation
import SwiftData
import Testing
@testable import Sereno

// El 22 de diciembre de 2026 es martes.
private let hoy = Dia(clave: "2026-12-22")

@MainActor
struct VariasVecesTests {
    let contenedor = Deposito.enMemoria()
    var diario: Diario { Diario(contexto: contenedor.mainContext) }

    private func agua(_ veces: Int = 6, momento: Momento? = nil, hoy: Dia = hoy) throws -> Actividad {
        try diario.agregar("Tomar agua", momento: momento, frecuencia: .diario, vecesAlDia: veces, hoy: hoy)
    }

    @Test func cadaToqueSumaUnaYLlegaALaMeta() throws {
        let a = try agua(3)
        for van in 1...3 {
            #expect(!a.hecha(hoy))
            try diario.avanzar(a, true, en: hoy)
            #expect(a.cuenta(hoy) == van)
        }
        #expect(a.hecha(hoy) && a.marcas.count == 1)
        // De ahí no pasa, y quitar una la deja pendiente.
        try diario.avanzar(a, true, en: hoy)
        #expect(a.cuenta(hoy) == 3)
        try diario.avanzar(a, false, en: hoy)
        #expect(a.cuenta(hoy) == 2 && !a.hecha(hoy))
    }

    @Test func alternarSumaYCompletaVuelveACero() throws {
        let a = try agua(2)
        try diario.alternar(a, en: hoy)
        try diario.alternar(a, en: hoy)
        #expect(a.hecha(hoy))
        try diario.alternar(a, en: hoy)
        #expect(a.cuenta(hoy) == 0 && a.marcas.isEmpty)
        try diario.avanzar(a, false, en: hoy)
        #expect(a.cuenta(hoy) == 0)
    }

    @Test func repetirElMismoToqueDelWidgetNoSumaDosVeces() throws {
        let a = try agua()
        try diario.anotar(a, cuantas: 3, en: hoy)
        try diario.anotar(a, cuantas: 3, en: hoy)
        #expect(a.cuenta(hoy) == 3)
        let cosa = ResumenDeMomento([a], fecha: hoy.fecha(hora: 15, minuto: 0)).cosas.first
        #expect(cosa?.avance == "3 de 6" && cosa?.hecha == false)
    }

    @Test func cambiarLaMetaNoTocaLosDiasPasados() throws {
        let a = try agua(6, hoy: hoy.sumando(-1))
        try diario.marcar(a, hecha: true, en: hoy.sumando(-1))
        try diario.anotar(a, cuantas: 5, en: hoy)
        try diario.cambiar(a, nombre: a.nombre, icono: nil, momento: nil, dias: Set(DiaDeSemana.allCases), vecesAlDia: 8, despuesDe: nil, hoy: hoy)
        #expect(a.hecha(hoy.sumando(-1)) && a.meta(hoy.sumando(-1)) == 6)
        #expect(a.meta(hoy) == 8 && !a.hecha(hoy))
        try diario.cambiar(a, nombre: a.nombre, icono: nil, momento: nil, dias: Set(DiaDeSemana.allCases), vecesAlDia: 4, despuesDe: nil, hoy: hoy)
        #expect(a.hecha(hoy) && a.cuenta(hoy) == 4)
    }

    @Test func loDeTodoElDiaSaleEnLosTresYSeCuentaUnaVez() throws {
        let leer = try diario.agregar("Leer", momento: .noche, frecuencia: .diario, hoy: hoy)
        let a = try agua()
        for momento in Momento.allCases {
            #expect(Lista([a, leer], momento: momento, dia: hoy).todas.contains { $0.id == a.id })
        }
        #expect(Lista([a, leer], momento: .noche, dia: hoy).todas.map(\.nombre) == ["Leer", "Tomar agua"])
        let grupos = Lista.delDia([a, leer], hoy)
        #expect(grupos.map(\.titulo) == ["Noche", "Todo el día"])
        #expect(grupos.flatMap(\.actividades).count == 2)
        #expect(a.descripcion(ancla: nil) == "Todo el día. 6 veces al día")
    }

    @Test func unDiaAMediasCuentaEnProporcion() throws {
        let a = try agua(4, hoy: hoy.sumando(-2))
        try diario.marcar(a, hecha: true, en: hoy.sumando(-2))
        try diario.anotar(a, cuantas: 2, en: hoy.sumando(-1))
        let r = Registro(a, hoy: hoy), n = hoy.numeroDeDia
        let cuenta = r.cuenta(n - 2...n - 1, hoy: n, conLoQueFaltaHoy: false)
        #expect(cuenta.porCiento == 75 && cuenta.texto == "1 de 2")
        #expect(r.huella(n - 1) == .aMedias && r.parte(n - 1) == 0.5)
        #expect(a.semana(hasta: hoy).suffix(3) == [.hecha, .aMedias, .pendiente])
        #expect(a.veces == 1)
    }
}

@MainActor
struct PorSemanaTests {
    let contenedor = Deposito.enMemoria()
    var diario: Diario { Diario(contexto: contenedor.mainContext) }
    private let lunes = Dia(clave: "2026-12-14")

    private func ejercicio(desde: Dia = Dia(clave: "2026-12-07")) throws -> Actividad {
        try diario.agregar("Ejercicio", momento: .manana, frecuencia: .porSemana(3), hoy: desde)
    }

    private func hacer(_ a: Actividad, _ dias: Int...) throws {
        for d in dias { try diario.marcar(a, hecha: true, en: lunes.sumando(d)) }
    }

    @Test func alCumplirDescansaHastaElLunes() throws {
        let a = try ejercicio()
        try hacer(a, 0, 1, 2)
        #expect(a.toca(lunes.sumando(2)) && !a.toca(lunes.sumando(3)) && !a.toca(lunes.sumando(6)))
        #expect(a.toca(lunes.sumando(7)))
        #expect(a.textoDeLaSemana(hoy: lunes.sumando(2))?.detalle == "Semana cumplida. Vuelve el lunes.")
        #expect(a.descripcion(ancla: nil) == "Por la mañana. 3 veces por semana")
    }

    @Test func losDiasLibresNoSonFaltas() throws {
        let a = try ejercicio()
        try hacer(a, -7, -5, -3, 0, 2, 5)
        let r = Registro(a, hoy: hoy), n = lunes.numeroDeDia
        let cuenta = r.cuenta(n - 7...n + 6, hoy: hoy.numeroDeDia, conLoQueFaltaHoy: false)
        #expect(cuenta == Cuenta(hechas: 6, tocaban: 6))
        #expect(r.huella(n + 1) == .descanso)
        #expect(a.descansoSugerido(hoy: hoy) == nil)
    }

    @Test func soloFaltaLoQueNoSeCumplio() throws {
        let a = try ejercicio()
        // Una de tres: faltaron dos.
        try hacer(a, 1)
        let r = Registro(a, hoy: hoy), n = lunes.numeroDeDia
        #expect(r.cuenta(n...n + 6, hoy: hoy.numeroDeDia, conLoQueFaltaHoy: false) == Cuenta(hechas: 1, tocaban: 3))
        // Hoy, martes, todavía alcanza la semana: se puede hacer, pero no cuenta como pendiente.
        #expect(!r.toca(hoy.numeroDeDia) && r.huella(hoy.numeroDeDia) == .pendiente)
    }

    @Test func laPrimeraSemanaPideEnProporcion() throws {
        // Creada el sábado: en dos días no cabe pedir tres.
        let a = try ejercicio(desde: lunes.sumando(5))
        let r = Registro(a, hoy: hoy), n = lunes.numeroDeDia
        #expect(r.cuenta(n...n + 6, hoy: hoy.numeroDeDia, conLoQueFaltaHoy: false).tocaban == 0)
    }

    @Test func laCuadriculaDiceSiSeCumplio() throws {
        let a = try ejercicio()
        try hacer(a, -7, -6, -5, 0)
        let semanas = a.cuadricula(semanas: 4, hoy: hoy)
        #expect(Actividad.porSemana(semanas) == [nil, 3, 1, 0])
        #expect(!semanas.joined().contains(.sinHacer))
    }
}

@MainActor
struct CorregirTests {
    let contenedor = Deposito.enMemoria()
    var diario: Diario { Diario(contexto: contenedor.mainContext) }

    @Test func corrigeVariosDiasDeUnaVez() throws {
        let a = try diario.agregar("Leer", momento: .noche, frecuencia: .diario, hoy: hoy.sumando(-5))
        try diario.marcar(a, hecha: true, en: hoy.sumando(-1))
        try diario.corregir(a, [hoy.sumando(-1): false, hoy.sumando(-3): true, hoy.sumando(-2): true])
        #expect(Set(a.marcas.map(\.dia)) == [hoy.sumando(-3).clave, hoy.sumando(-2).clave])
        // Sin hora: no se sabe a qué hora fue.
        #expect(a.marcas.allSatisfy { $0.cuando == nil })
    }

    @Test func marcarAntesDeCrearlaNoInventaFaltas() throws {
        let a = try diario.agregar("Leer", momento: .noche, frecuencia: .diario, hoy: hoy.sumando(-1))
        try diario.marcar(a, hecha: true, en: hoy.sumando(-30))
        let r = Registro(a, hoy: hoy), n = hoy.numeroDeDia
        #expect(r.cuenta(n - 30...n - 1, hoy: n, conLoQueFaltaHoy: false) == Cuenta(hechas: 1, tocaban: 2))
        #expect(a.cuadricula(hoy: hoy).joined().count { $0 == .sinHacer } == 1)
    }

    @Test func losMesesYSusDias() {
        #expect(hoy.primeroDelMes().clave == "2026-12-01" && hoy.primeroDelMes(sumando: 1).clave == "2027-01-01")
        #expect(Dia(clave: "2027-03-31").primeroDelMes(sumando: -1).suMes.count == 28)
        #expect(hoy.suMes.count == 31 && hoy.suMes.last?.numero == 31)
        #expect(hoy.mesYAnio == "Diciembre 2026" && hoy.mes == "diciembre")
        #expect(hoy.lunes.clave == "2026-12-21")
    }
}

@MainActor
struct OrdenarTests {
    let contenedor = Deposito.enMemoria()
    var diario: Diario { Diario(contexto: contenedor.mainContext) }

    private func crear(_ nombre: String, _ momento: Momento?, despuesDe: Actividad? = nil) throws -> Actividad {
        try diario.agregar(nombre, momento: momento, frecuencia: .diario, despuesDe: despuesDe, hoy: hoy)
    }

    private func nombres(_ momento: Momento) throws -> [String] {
        Lista(try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()), momento: momento, dia: hoy).todas.map(\.nombre)
    }

    @Test func cambiaElOrdenYElMomento() throws {
        let cama = try crear("Cama", .manana), leer = try crear("Leer", .manana), cena = try crear("Cenar", .noche)
        try diario.ordenar([(.manana, [leer]), (.tarde, []), (.noche, [cama, cena])])
        #expect(try nombres(.manana) == ["Leer"])
        #expect(try nombres(.noche) == ["Cama", "Cenar"])
    }

    @Test func alSepararseDeSuAnclaLaSuelta() throws {
        let desayunar = try crear("Desayunar", .manana)
        let dientes = try crear("Dientes", .manana, despuesDe: desayunar)
        try diario.ordenar([(.manana, [desayunar, dientes])])
        #expect(dientes.despuesDe == desayunar.id)
        try diario.ordenar([(.manana, [dientes, desayunar])])
        #expect(dientes.despuesDe == nil)

        let agua = try crear("Agua", .manana, despuesDe: desayunar)
        try diario.ordenar([(.manana, [dientes, agua]), (.tarde, [desayunar])])
        #expect(agua.despuesDe == nil && desayunar.momento == .tarde)
    }
}

@MainActor
struct DatosTests {
    private func enCarpeta(_ probar: (URL) throws -> Void) throws {
        let carpeta = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: carpeta) }
        try probar(carpeta)
    }

    /// Una base como la dejaba la versión anterior de la app.
    private func deAntes(_ archivo: URL) throws {
        let esquema = Schema(versionedSchema: EsquemaV1.self)
        let viejo = try ModelContainer(for: esquema, configurations: ModelConfiguration(schema: esquema, url: archivo))
        let a = EsquemaV1.Actividad(id: UUID(), nombre: "Leer", momento: "noche", orden: 2, dias: [0, 2, 4], creadaEl: "2026-12-01")
        a.pausas = [Pausa(desde: "2026-12-05", vuelve: "2026-12-07")]
        a.espera = 30
        viejo.mainContext.insert(a)
        for dia in ["2026-12-02", "2026-12-04"] { viejo.mainContext.insert(EsquemaV1.Marca(dia: dia, cuando: .now, actividad: a)) }
        try viejo.mainContext.save()
    }

    @Test func alActualizarNoSePierdeNada() throws {
        try enCarpeta { carpeta in
            let archivo = carpeta.appending(path: "datos.store")
            try deAntes(archivo)
            let nuevo = try Deposito.contenedor(archivo)
            let a = try #require(try nuevo.mainContext.fetch(FetchDescriptor<Actividad>()).first)
            #expect(a.nombre == "Leer" && a.momento == .noche && a.orden == 2 && a.dias == [0, 2, 4] && a.espera == 30)
            #expect(a.pausas == [Pausa(desde: "2026-12-05", vuelve: "2026-12-07")])
            #expect(a.porSemana == nil && a.vecesAlDia == 1 && !a.todoElDia)
            #expect(a.veces == 2 && a.hecha(Dia(clave: "2026-12-02")) && a.marcas.allSatisfy { $0.cuando != nil })
            // Y se puede seguir usando.
            try Diario(contexto: nuevo.mainContext).marcar(a, hecha: true, en: hoy)
            #expect(a.veces == 3)
        }
    }

    @Test func unaCopiaDeLaVersionAnteriorTambienSirve() throws {
        try enCarpeta { carpeta in
            let copia = carpeta.appending(path: "vieja.copia")
            try deAntes(carpeta.appending(path: "datos.store"))
            try Copias.copiar(de: carpeta.appending(path: "datos.store"), a: copia)
            let antes = try Data(contentsOf: copia)
            let contenido = try Copias.abrir(copia) { try Contenido($0) }
            #expect(contenido.actividades == 1 && contenido.marcas == 2 && contenido.desde?.clave == "2026-12-01")
            // Verla no la cambia.
            #expect(try Data(contentsOf: copia) == antes)
        }
    }

    @Test func restaurarTraeTodoIgual() throws {
        try enCarpeta { carpeta in
            let archivo = carpeta.appending(path: "origen.store"), copia = carpeta.appending(path: "Sereno.sereno")
            let origen = try Deposito.contenedor(archivo)
            let diario = Diario(contexto: origen.mainContext)
            let cenar = try diario.agregar("Cenar", momento: .noche, frecuencia: .diario, hoy: hoy.sumando(-9))
            let leer = try diario.agregar("Leer", momento: .noche, frecuencia: .porSemana(3), despuesDe: cenar, espera: 20, hoy: hoy.sumando(-9))
            let agua = try diario.agregar("Agua", momento: nil, frecuencia: .diario, vecesAlDia: 6, hoy: hoy.sumando(-9))
            try diario.anotar(agua, cuantas: 4, en: hoy)
            try diario.marcar(leer, hecha: true, en: hoy.sumando(-2))
            try diario.pausar(cenar, hoy: hoy, vuelve: hoy.sumando(7))
            try Copias.copiar(de: archivo, a: copia)

            let destino = Deposito.enMemoria()
            let otro = Diario(contexto: destino.mainContext)
            try otro.marcar(otro.agregar("Se va", momento: .tarde, frecuencia: .diario, hoy: hoy), hecha: true, en: hoy)
            try Copias.abrir(copia) { try otro.reemplazar(con: $0) }

            let todas = try destino.mainContext.fetch(FetchDescriptor<Actividad>())
            #expect(Set(todas.map(\.id)) == [cenar.id, leer.id, agua.id])
            #expect(try destino.mainContext.fetchCount(FetchDescriptor<Marca>()) == 2)
            let a = try #require(todas.first { $0.id == agua.id }), l = try #require(todas.first { $0.id == leer.id })
            #expect(a.cuenta(hoy) == 4 && a.meta(hoy) == 6 && a.todoElDia)
            #expect(l.despuesDe == cenar.id && l.espera == 20 && l.porSemana == 3 && l.hecha(hoy.sumando(-2)))
            #expect(todas.first { $0.id == cenar.id }?.pausas == cenar.pausas)
        }
    }

    @Test func otroArchivoNoSeTomaPorCopia() throws {
        try enCarpeta { carpeta in
            let texto = carpeta.appending(path: "notas.sereno"), vacio = carpeta.appending(path: "vacio.sereno")
            try Data("no soy una copia".utf8).write(to: texto)
            try Data().write(to: vacio)
            for archivo in [texto, vacio] {
                #expect(throws: (any Error).self) { try Copias.abrir(archivo) { try Contenido($0) } }
            }
        }
    }

    @Test func losIconosEstanTodosEnSuGrupo() {
        let repartidos = Icono.Grupo.allCases.flatMap(\.iconos)
        #expect(repartidos.count == Icono.allCases.count && Set(repartidos) == Set(Icono.allCases))
    }
}
