import Foundation
import SwiftData
import Testing
@testable import Sereno

private func fecha(_ dia: Int, _ hora: Int, _ minuto: Int = 0) -> Date {
    Calendar.sereno.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: hora, minute: minuto))!
}

struct DiaTests {
    @Test func laMadrugadaCuentaParaElDiaAnterior() {
        #expect(Dia(fecha: fecha(23, 0, 30)).clave == "2026-12-22")
        #expect(Dia(fecha: fecha(23, 3, 59)).clave == "2026-12-22")
        #expect(Dia(fecha: fecha(23, 4)).clave == "2026-12-23")
    }

    @Test func cruzaMesesYAnios() {
        #expect(Dia(clave: "2026-12-31").sumando(1).clave == "2027-01-01")
        #expect(Dia(clave: "2028-03-01").sumando(-1).clave == "2028-02-29")
    }

    @Test func textosYDiaDeSemana() {
        let dia = Dia(clave: "2026-12-22")
        #expect(dia.sumando(-1).corto == "lunes 21")
        #expect(dia.diaDeSemana == .martes)
        #expect(Dia(clave: "2026-12-27").diaDeSemana == .domingo)
        #expect(dia.ultimosSiete.map(\.clave).first == "2026-12-16")
        #expect(dia.ultimosSiete.last == dia)
    }

    @Test(arguments: [(3, Momento.noche), (4, .manana), (11, .manana), (12, .tarde), (18, .tarde), (19, .noche), (23, .noche)])
    func momentoSegunLaHora(hora: Int, esperado: Momento) {
        #expect(Momento.actual(fecha(22, hora)) == esperado)
    }
}

@MainActor
struct DiarioTests {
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

    private func lista(_ momento: Momento, _ dia: Dia? = nil) throws -> Lista {
        Lista(try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()), momento: momento, dia: dia ?? hoy)
    }

    @Test func siembraUnaSolaVez() throws {
        try diario.sembrarSiVacio(hoy: hoy)
        #expect(try contenedor.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)
        #expect(try contenedor.mainContext.fetchCount(FetchDescriptor<Marca>()) == 0)
    }

    @Test func marcarYDesmarcarSoloCambiaEseDia() throws {
        let cama = try #require(try lista(.manana).habitos.first)
        try diario.alternar(cama, en: hoy)
        try diario.alternar(cama, en: hoy.sumando(-1))
        #expect(cama.hecha(hoy) && cama.hecha(hoy.sumando(-1)))
        try diario.alternar(cama, en: hoy)
        #expect(!cama.hecha(hoy) && cama.hecha(hoy.sumando(-1)))
        #expect(try contenedor.mainContext.fetchCount(FetchDescriptor<Marca>()) == 1)
    }

    @Test func laNuevaVaDespuesDeSuAncla() throws {
        let desayunar = try #require(try lista(.manana).habitos.first { $0.nombre == "Desayunar" })
        let nueva = try diario.agregar("  Regar las plantas ", momento: .manana, frecuencia: .diario, despuesDe: desayunar, hoy: hoy)
        #expect(nueva.despuesDe == desayunar.id)
        #expect(try lista(.manana).habitos.map(\.nombre) == [
            "Tender la cama", "Bañarme", "Desayunar", "Regar las plantas", "Lavarme los dientes", "Tomar agua",
        ])
    }

    @Test func sinAnclaVaAlFinal() throws {
        try diario.agregar("Escribir", momento: .noche, frecuencia: .diario, hoy: hoy)
        #expect(try lista(.noche).habitos.last?.nombre == "Escribir")
    }

    @Test func soloHoyNoSeAcumula() throws {
        try diario.agregar("Comprar pan", momento: .manana, frecuencia: .soloHoy, hoy: hoy)
        #expect(try lista(.manana).soloHoy.map(\.nombre) == ["Comprar pan"])
        #expect(try lista(.manana, hoy.sumando(1)).soloHoy.isEmpty)
    }

    @Test func algunosDiasSoloApareceCuandoToca() throws {
        let nueva = try diario.agregar("Regar", momento: .tarde, frecuencia: .algunosDias([.lunes, .jueves]), hoy: hoy)
        #expect(!nueva.toca(hoy))
        #expect(nueva.toca(hoy.sumando(2)))
        // Miércoles 16 a martes 22: solo tocaban el jueves 17 y el lunes 21.
        try diario.alternar(nueva, en: hoy.sumando(-1))
        #expect(nueva.semana(hasta: hoy) == [.descanso, .pendiente, .descanso, .descanso, .descanso, .hecha, .descanso])
    }

    @Test func textoDeEstado() {
        #expect(Lista.estado(faltan: 4) == "Quedan 4, a tu paso.")
        #expect(Lista.estado(faltan: 1) == "Queda 1, cuando puedas.")
        #expect(Lista.estado(faltan: 0) == "Todo hecho. No hay nada más que mirar aquí.")
    }

    @Test func loMarcadoSigueAlVolverAAbrir() throws {
        let archivo = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        defer { try? FileManager.default.removeItem(at: archivo) }
        func abrir() throws -> ModelContainer {
            try ModelContainer(for: Actividad.self, Marca.self, configurations: ModelConfiguration(url: archivo))
        }
        do {
            let c = try abrir()
            let d = Diario(contexto: c.mainContext)
            let a = try d.agregar("Leer", momento: .noche, frecuencia: .diario, hoy: hoy)
            try d.alternar(a, en: hoy)
        }
        let c = try abrir()
        let a = try #require(try c.mainContext.fetch(FetchDescriptor<Actividad>()).first)
        #expect(a.nombre == "Leer" && a.hecha(hoy))
    }
}

@MainActor
struct HabitoTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    private let hoy = Dia(clave: "2026-12-22")

    init() throws {
        contenedor = try ModelContainer(
            for: Actividad.self, Marca.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        diario = Diario(contexto: contenedor.mainContext)
    }

    /// Crea un hábito y marca los días de `patron`, que termina ayer.
    private func habito(_ patron: String, frecuencia: Frecuencia = .diario) throws -> Actividad {
        let a = try diario.agregar("Leer", momento: .noche, frecuencia: frecuencia, hoy: hoy.sumando(-patron.count))
        for (i, d) in patron.enumerated() where d == "1" {
            try diario.alternar(a, en: hoy.sumando(i - patron.count))
        }
        return a
    }

    @Test(arguments: [(0, Etapa.empezando), (19, .empezando), (20, .tomandoForma), (59, .tomandoForma), (60, .yaEsTuyo)])
    func etapas(veces: Int, esperada: Etapa) {
        #expect(Etapa(veces: veces) == esperada)
    }

    @Test func resumenDeVeces() throws {
        let a = try habito("")
        #expect(a.resumenDeVeces == "Aún sin marcar")
        try diario.alternar(a, en: hoy)
        #expect(a.resumenDeVeces == "1 vez desde el 22 de diciembre")
        try diario.alternar(a, en: hoy.sumando(-1))
        #expect(a.resumenDeVeces == "2 veces desde el 21 de diciembre")
    }

    @Test func cuadriculaDeLunesADomingo() throws {
        // Creado el jueves 17; hecho jueves y sábado. Hoy es martes 22.
        let a = try habito("10100")
        let c = a.cuadricula(semanas: 2, hoy: hoy)
        #expect(c[0] == [.fuera, .fuera, .fuera, .hecho, .sinHacer, .hecho, .sinHacer])
        #expect(c[1] == [.sinHacer, .hoy, .fuera, .fuera, .fuera, .fuera, .fuera])
        try diario.descansar(.domingo, de: a)
        #expect(a.cuadricula(semanas: 2, hoy: hoy)[0].last == .descanso)
    }

    @Test func sugiereDescansarElDiaQueSiempreFalta() throws {
        // 28 días que empiezan en martes: todo menos los domingos (posición 5).
        let a = try habito(String(repeating: "1111101", count: 4))
        #expect(a.descansoSugerido(hoy: hoy) == .domingo)
        try diario.descansar(.domingo, de: a)
        #expect(a.descansoSugerido(hoy: hoy) == nil)
        #expect(!a.toca(Dia(clave: "2026-12-27")))
    }

    @Test func noInsisteSiSeDejaIgual() throws {
        let a = try habito(String(repeating: "1111101", count: 4))
        try diario.noDescansar(.domingo, de: a)
        #expect(a.descansoSugerido(hoy: hoy) == nil)
        #expect(a.toca(Dia(clave: "2026-12-27")))
    }

    @Test func noSugiereSinHistorialSuficienteNiSiFaltaCasiTodo() throws {
        #expect(try habito(String(repeating: "1111101", count: 3)).descansoSugerido(hoy: hoy) == nil)
        #expect(try habito(String(repeating: "1000000", count: 4)).descansoSugerido(hoy: hoy) == nil)
    }

    @Test func descripcion() throws {
        let dientes = try diario.agregar("Lavarme los dientes", momento: .noche, frecuencia: .diario, hoy: hoy)
        let leer = try diario.agregar("Leer", momento: .noche, frecuencia: .diario, despuesDe: dientes, hoy: hoy)
        #expect(leer.descripcion(ancla: dientes) == "De noche, después de lavarme los dientes")
        let regar = try diario.agregar("Regar", momento: .manana, frecuencia: .algunosDias([.lunes, .jueves]), hoy: hoy)
        #expect(regar.descripcion(ancla: nil) == "Por la mañana. Lunes y jueves")
        try diario.descansar(.domingo, de: leer)
        #expect(leer.descripcion(ancla: nil) == "De noche. Todos los días menos los domingos")
        try diario.descansar(.sabado, de: leer)
        #expect(leer.descripcion(ancla: nil) == "De noche. Todos los días menos los sábados y domingos")
    }
}

@MainActor
struct CambiosTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    private let hoy = Dia(clave: "2026-12-22")

    init() throws {
        contenedor = try ModelContainer(
            for: Actividad.self, Marca.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        diario = Diario(contexto: contenedor.mainContext)
        try diario.sembrarSiVacio(hoy: hoy.sumando(-40))
    }

    private func habitos(_ momento: Momento, _ dia: Dia? = nil) throws -> [Actividad] {
        Lista(try contenedor.mainContext.fetch(FetchDescriptor<Actividad>()), momento: momento, dia: dia ?? hoy).habitos
    }

    private func leer() throws -> Actividad { try #require(try habitos(.noche).last) }

    @Test func agregarNoDesmarcaNada() throws {
        let tarde = try habitos(.tarde)
        for actividad in tarde { try diario.marcar(actividad, hecha: true, en: hoy) }
        let cama = try #require(try habitos(.manana).first)
        try diario.agregar("Meditar", momento: .manana, frecuencia: .diario, despuesDe: cama, hoy: hoy)
        try diario.agregar("Regar", momento: .tarde, frecuencia: .diario, despuesDe: tarde[0], hoy: hoy)
        try diario.agregar("Comprar pan", momento: .tarde, frecuencia: .soloHoy, hoy: hoy)
        let guardadas = try ModelContext(contenedor).fetch(FetchDescriptor<Marca>())
        #expect(tarde.allSatisfy { $0.hecha(hoy) } && guardadas.count == 4)
    }

    @Test func marcarDosVecesNoDuplica() throws {
        let leer = try leer()
        try diario.marcar(leer, hecha: true, en: hoy)
        try diario.marcar(leer, hecha: true, en: hoy)
        #expect(leer.veces == 1 && leer.hecha(hoy))
        try diario.marcar(leer, hecha: false, en: hoy)
        try diario.marcar(leer, hecha: false, en: hoy)
        #expect(leer.veces == 0)
    }

    @Test func pausaDeUnaSemanaVuelveSola() throws {
        let leer = try leer()
        try diario.pausar(leer, hoy: hoy, vuelve: hoy.sumando(7))
        #expect(try !habitos(.noche).contains(leer))
        #expect(try !habitos(.noche, hoy.sumando(6)).contains(leer))
        #expect(try habitos(.noche, hoy.sumando(7)).contains(leer))
        // Ayer no cambia.
        #expect(leer.toca(hoy.sumando(-1)))
        let texto = leer.textoDePausa(try #require(leer.pausa(en: hoy)), hoy: hoy)
        #expect(texto == ("En pausa hasta el martes 29", "Ese día vuelve solo a tu noche."))
    }

    @Test func pausaAbiertaYLejana() throws {
        let leer = try leer()
        try diario.pausar(leer, hoy: hoy, vuelve: nil)
        #expect(!leer.toca(hoy.sumando(400)))
        #expect(leer.textoDePausa(leer.pausas[0], hoy: hoy).titulo == "En pausa")
        let mes = Pausa(desde: hoy.clave, vuelve: hoy.unMesDespues.clave)
        #expect(leer.textoDePausa(mes, hoy: hoy).titulo == "En pausa hasta el 22 de enero")
        #expect(hoy.unMesDespues.breve == "22 de ene")
        #expect(Dia(clave: "2027-01-31").unMesDespues.clave == "2027-02-28")
    }

    @Test func retomarElMismoDiaNoDejaRastro() throws {
        let leer = try leer()
        try diario.pausar(leer, hoy: hoy, vuelve: nil)
        try diario.retomar(leer, hoy: hoy)
        #expect(leer.pausas.isEmpty && leer.toca(hoy))
    }

    @Test func losDiasEnPausaNoCuentanComoFaltas() throws {
        let leer = try leer()
        try diario.pausar(leer, hoy: hoy.sumando(-3), vuelve: nil)
        try diario.retomar(leer, hoy: hoy)
        #expect(leer.toca(hoy) && !leer.toca(hoy.sumando(-1)) && leer.toca(hoy.sumando(-4)))
        #expect(leer.semana(hasta: hoy).suffix(4) == [.descanso, .descanso, .descanso, .pendiente])
        #expect(leer.cuadricula(semanas: 1, hoy: hoy)[0][0] == .fuera)
        #expect(leer.descansoSugerido(hoy: hoy) == nil)
    }

    @Test func loHechoHoySigueALaVistaAlPausar() throws {
        let leer = try leer()
        try diario.alternar(leer, en: hoy)
        try diario.pausar(leer, hoy: hoy, vuelve: nil)
        #expect(try habitos(.noche).contains(leer))
        #expect(try !habitos(.noche, hoy.sumando(1)).contains(leer))
    }

    @Test func cambiarConservaElHistorialYElLugar() throws {
        let leer = try leer()
        try diario.alternar(leer, en: hoy)
        try diario.cambiar(leer, nombre: " Leer un rato ", icono: nil, momento: .noche, dias: [.lunes, .martes], despuesDe: nil)
        #expect(leer.nombre == "Leer un rato" && leer.veces == 1 && leer.dias == [0, 1])
        #expect(try habitos(.noche).last == leer)
    }

    @Test func editarLoDeSoloHoyNoLoVuelveHabito() throws {
        let pan = try diario.agregar("Comprar pan", momento: .manana, frecuencia: .soloHoy, hoy: hoy)
        try diario.alternar(pan, en: hoy)
        try diario.cambiar(pan, nombre: "Comprar leche", icono: .vaso, momento: .tarde, dias: [], despuesDe: nil)
        #expect(!pan.esHabito && pan.hecha(hoy) && pan.icono == .vaso)
        #expect(pan.toca(hoy) && !pan.toca(hoy.sumando(1)))
    }

    @Test func elIconoSigueAlNombreHastaQueSeElige() throws {
        let leer = try leer()
        #expect(leer.icono == .libro && leer.iconoElegido == nil)
        try diario.cambiar(leer, nombre: "Regar", icono: nil, momento: .noche, dias: Set(DiaDeSemana.allCases), despuesDe: nil)
        #expect(leer.icono == .planta)
        try diario.cambiar(leer, nombre: "Regar", icono: .luna, momento: .noche, dias: Set(DiaDeSemana.allCases), despuesDe: nil)
        #expect(leer.icono == .luna)
        #expect(try diario.agregar("Correr", icono: .estrella, momento: .tarde, frecuencia: .diario, hoy: hoy).icono == .estrella)
    }

    @Test func cambiarDeAnclaLoMueve() throws {
        let leer = try leer()
        let cenar = try #require(try habitos(.noche).first)
        try diario.cambiar(leer, nombre: "Leer", icono: nil, momento: .noche, dias: Set(DiaDeSemana.allCases), despuesDe: cenar)
        #expect(try habitos(.noche).map(\.nombre) == ["Cenar", "Leer", "Preparar la ropa", "Lavarme los dientes"])
        // Si ahora Cenar va después de Leer, Leer deja de apoyarse en Cenar.
        try diario.cambiar(cenar, nombre: "Cenar", icono: nil, momento: .noche, dias: Set(DiaDeSemana.allCases), despuesDe: leer)
        #expect(leer.despuesDe == nil && cenar.despuesDe == leer.id)
        #expect(try habitos(.noche).map(\.nombre) == ["Leer", "Cenar", "Preparar la ropa", "Lavarme los dientes"])
    }

    @Test func cambiarDeMomentoSueltaLoQueSeApoyabaEnEl() throws {
        let leer = try leer()
        let nuevo = try diario.agregar("Meditar", momento: .noche, frecuencia: .diario, despuesDe: leer, hoy: hoy)
        try diario.cambiar(leer, nombre: "Leer", icono: nil, momento: .tarde, dias: Set(DiaDeSemana.allCases), despuesDe: nil)
        #expect(try habitos(.tarde).last == leer)
        #expect(nuevo.despuesDe == nil)
    }

    @Test func quitarBorraConSusMarcas() throws {
        let leer = try leer()
        let nuevo = try diario.agregar("Meditar", momento: .noche, frecuencia: .diario, despuesDe: leer, hoy: hoy)
        try diario.alternar(leer, en: hoy)
        try diario.alternar(nuevo, en: hoy)
        try diario.quitar(leer)
        #expect(try habitos(.noche).map(\.nombre) == ["Cenar", "Preparar la ropa", "Lavarme los dientes", "Meditar"])
        #expect(nuevo.despuesDe == nil && nuevo.hecha(hoy))
        #expect(try contenedor.mainContext.fetchCount(FetchDescriptor<Marca>()) == 1)
    }

    @Test func laPausaSeGuardaEnDisco() throws {
        let archivo = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).store")
        defer { try? FileManager.default.removeItem(at: archivo) }
        func abrir() throws -> ModelContainer {
            try ModelContainer(for: Actividad.self, Marca.self, configurations: ModelConfiguration(url: archivo))
        }
        do {
            let c = try abrir()
            let d = Diario(contexto: c.mainContext)
            let a = try d.agregar("Leer", momento: .noche, frecuencia: .diario, hoy: hoy)
            try d.pausar(a, hoy: hoy, vuelve: hoy.sumando(7))
        }
        let c = try abrir()
        let a = try #require(try c.mainContext.fetch(FetchDescriptor<Actividad>()).first)
        #expect(a.pausas == [Pausa(desde: "2026-12-22", vuelve: "2026-12-29")])
    }
}

struct IconoTests {
    @Test(arguments: [
        ("Tender la cama", .cama), ("Bañarme", .ducha), ("Desayunar", .tazon), ("Lavarme los dientes", .cepillo),
        ("Tomar agua", .vaso), ("Comer", .cubiertos), ("Caminar 15 minutos", .caminar), ("Lavar los trastes", .plato),
        ("Estirarme", .estirar), ("Cenar", .cubiertos), ("Preparar la ropa", .camisa), ("Leer", .libro),
        ("Comprar pan", .pan), ("Llamar a mamá", .telefono), ("LAVAR LA ROPA", .lavadora), ("Tomar café", .cafe),
        ("Meditar", .respirar), ("Medicinas", .pastilla), ("Pasear al perro", .huella), ("Barrer", .escoba),
        ("Lavarme las manos", .jabon), ("Peinarme", .peine), ("Pagar la luz", .cartera), ("Cocinar", .olla),
        ("Leer a diario", .libro), ("Escribir en mi diario", .lapiz),
        // Que empiece parecido no basta.
        ("Mirar la pantalla", .estrella), ("Ir al banco", .estrella), ("", .estrella),
    ] as [(String, Icono)])
    func seSugierePorElNombre(nombre: String, esperado: Icono) {
        #expect(Icono.sugerido(para: nombre) == esperado)
    }
}

struct WidgetsTests {
    private func cosas(_ hechas: String) -> ResumenDeMomento {
        ResumenDeMomento(dia: Dia(clave: "2026-12-22"), momento: .manana, cosas: hechas.enumerated().map { i, h in
            .init(id: UUID(), nombre: "\(i)", hecha: h == "1", semana: [])
        })
    }

    @Test func estadoYSiguiente() {
        #expect(cosas("").estado == "Nada por ahora")
        #expect(cosas("11").estado == "Todo listo")
        #expect(cosas("101").estado == "Queda 1")
        #expect(cosas("1000").estado == "Quedan 3")
        #expect(cosas("1010").siguiente?.nombre == "1")
        #expect(cosas("11").siguiente == nil)
    }

    @Test(arguments: [("110000", "2345"), ("111100", "2345"), ("011111", "0345"), ("111111", "2345"), ("000000", "0123"), ("10", "01")])
    func cabePrimeroLoQueFalta(hechas: String, esperado: String) {
        #expect(cosas(hechas).visibles(4).map(\.nombre).joined() == esperado)
    }

    @Test func cambiaALasHorasDeCadaMomento() {
        #expect(Momento.cambios(desde: fecha(22, 13), cuantos: 3) == [fecha(22, 19), fecha(23, 4), fecha(23, 12)])
        #expect(Momento.cambios(desde: fecha(22, 4), cuantos: 1) == [fecha(22, 12)])
        #expect(Momento.cambios(desde: fecha(22, 2), cuantos: 1) == [fecha(22, 4)])
    }

    @Test func enlacesDeIdaYVuelta() {
        let id = UUID()
        #expect(Enlace(Enlace.momento(.tarde).url) == .momento(.tarde))
        #expect(Enlace(Enlace.habito(id).url) == .habito(id))
        #expect(Enlace(URL(string: "sereno://momento/otro")!) == nil)
        #expect(Enlace(URL(string: "https://momento/tarde")!) == nil)
    }
}

@MainActor
struct DepositoTests {
    private let hoy = Dia(clave: "2026-12-22")
    private let carpeta: URL

    init() throws {
        carpeta = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
    }

    private func abrir(_ nombre: String) throws -> ModelContainer {
        try ModelContainer(for: Actividad.self, Marca.self, configurations: ModelConfiguration(url: carpeta.appending(path: nombre)))
    }

    @Test func laMudanzaConservaTodoYDejaElOriginal() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let viejo = carpeta.appending(path: "viejo.store"), nuevo = carpeta.appending(path: "nuevo.store")
        // Sin cerrar la base: lo último sigue en el archivo «-wal», como cuando iOS cierra la app de golpe.
        let original = try abrir("viejo.store")
        let diario = Diario(contexto: original.mainContext)
        try diario.sembrarSiVacio(hoy: hoy)
        let primera = try #require(try original.mainContext.fetch(FetchDescriptor<Actividad>()).first)
        try diario.marcar(primera, hecha: true, en: hoy)

        try Deposito.mudar(de: viejo, a: nuevo)
        let mudado = try abrir("nuevo.store")
        #expect(try mudado.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)
        #expect(try mudado.mainContext.fetch(FetchDescriptor<Marca>()).map(\.actividad?.id) == [primera.id])
        #expect(try original.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)

        // Una segunda vez no pisa lo que ya se guardó en el nuevo.
        try Diario(contexto: mudado.mainContext).agregar("Nueva", momento: .tarde, frecuencia: .diario, hoy: hoy)
        try Deposito.mudar(de: viejo, a: nuevo)
        let otraVez = try abrir("nuevo.store")
        #expect(try otraVez.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 14)
    }

    @Test func unaMudanzaInterrumpidaSeRepite() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let viejo = carpeta.appending(path: "viejo.store"), nuevo = carpeta.appending(path: "nuevo.store")
        let original = try abrir("viejo.store")
        try Diario(contexto: original.mainContext).sembrarSiVacio(hoy: hoy)
        try Data("a medias".utf8).write(to: URL(filePath: nuevo.path + ".copia"))
        try Data("a medias".utf8).write(to: URL(filePath: nuevo.path + "-wal"))
        try Deposito.mudar(de: viejo, a: nuevo)
        let mudado = try abrir("nuevo.store")
        #expect(try mudado.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)
        withExtendedLifetime(original) {}
    }

    @Test func sinDatosAnterioresNoHaceNada() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let nuevo = carpeta.appending(path: "nuevo.store")
        try Deposito.mudar(de: carpeta.appending(path: "nada.store"), a: nuevo)
        #expect(!FileManager.default.fileExists(atPath: nuevo.path))
    }

    // MARK: Versiones y copias

    @Test func losDatosSinVersionSeAbrenIgual() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let archivo = carpeta.appending(path: "viejo.store")
        do {
            // Como los guardaba la app hasta la 0.1.
            let viejo = try abrir("viejo.store")
            try Diario(contexto: viejo.mainContext).sembrarSiVacio(hoy: hoy)
            let primera = try #require(try viejo.mainContext.fetch(FetchDescriptor<Actividad>()).first)
            try Diario(contexto: viejo.mainContext).marcar(primera, hecha: true, en: hoy)
        }
        let nuevo = try Deposito.contenedor(archivo)
        #expect(try nuevo.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)
        #expect(try nuevo.mainContext.fetchCount(FetchDescriptor<Marca>()) == 1)
    }

    @Test func laCopiaTraeHastaLoUltimoYSoloHayUnaPorDia() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let datos = carpeta.appending(path: "datos.store"), copias = Copias(carpeta: carpeta.appending(path: "Copias"))
        let abierto = try Deposito.contenedor(datos)
        try Diario(contexto: abierto.mainContext).sembrarSiVacio(hoy: hoy)
        // Con los datos todavía abiertos, como pasa en la app.
        try copias.guardar(datos, hoy: hoy)
        try Diario(contexto: abierto.mainContext).agregar("Nueva", momento: .tarde, frecuencia: .diario, hoy: hoy)
        try copias.guardar(datos, hoy: hoy)
        #expect(copias.todas.map(\.dia) == [hoy])
        let copia = try Deposito.contenedor(try #require(copias.todas.first).archivo)
        #expect(try copia.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)
    }

    @Test func quedanLasUltimasCincoCopias() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let datos = carpeta.appending(path: "datos.store"), copias = Copias(carpeta: carpeta.appending(path: "Copias"))
        let abierto = try Deposito.contenedor(datos)
        try Diario(contexto: abierto.mainContext).sembrarSiVacio(hoy: hoy)
        for i in 0..<8 { try copias.guardar(datos, hoy: hoy.sumando(i)) }
        #expect(copias.todas.map(\.dia) == (3..<8).reversed().map { hoy.sumando($0) })
    }

    @Test func unosDatosDanadosSeCambianPorLaCopiaSinBorrarlos() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let datos = carpeta.appending(path: "datos.store"), copias = Copias(carpeta: carpeta.appending(path: "Copias"))
        do {
            let abierto = try Deposito.contenedor(datos)
            try Diario(contexto: abierto.mainContext).sembrarSiVacio(hoy: hoy)
            try copias.guardar(datos, hoy: hoy)
        }
        for cola in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: datos.path + cola) }
        let basura = Data("esto no es una base de datos".utf8)
        try basura.write(to: datos)
        #expect(throws: (any Error).self) { try Deposito.contenedor(datos) }

        try copias.reponer(try #require(copias.todas.first), en: datos, ahora: Date(timeIntervalSince1970: 1))
        let repuesto = try Deposito.contenedor(datos)
        #expect(try repuesto.mainContext.fetchCount(FetchDescriptor<Actividad>()) == 13)
        #expect(try Data(contentsOf: copias.carpeta.appending(path: "apartados-1")) == basura)
        // La copia sigue ahí por si hace falta otra vez.
        #expect(copias.todas.count == 1)
    }

    @Test func sinDatosNoHayCopia() {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let copias = Copias(carpeta: carpeta.appending(path: "Copias"))
        #expect(throws: (any Error).self) { try copias.guardar(carpeta.appending(path: "nada.store"), hoy: hoy) }
        #expect(copias.todas.isEmpty)
    }

    @Test func unaMarcaRepetidaCuentaUnaVez() throws {
        defer { try? FileManager.default.removeItem(at: carpeta) }
        let base = try abrir("viejo.store")
        try Diario(contexto: base.mainContext).sembrarSiVacio(hoy: hoy)
        let primera = try #require(try base.mainContext.fetch(FetchDescriptor<Actividad>()).first)
        base.mainContext.insert(Marca(dia: hoy, actividad: primera))
        base.mainContext.insert(Marca(dia: hoy, actividad: primera))
        #expect(primera.veces == 1)
        try Diario(contexto: base.mainContext).marcar(primera, hecha: false, en: hoy)
        #expect(!primera.hecha(hoy))
    }
}
