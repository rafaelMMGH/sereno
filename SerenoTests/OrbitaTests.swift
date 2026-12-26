import Foundation
import SwiftUI
import Testing
@testable import Sereno

struct AcomodoTests {
    private let ids = (0..<20).map { _ in UUID() }

    private func pastillas(_ anchos: CGFloat...) -> [(id: UUID, ancho: CGFloat)] {
        anchos.enumerated().map { (ids[$0.offset], $0.element) }
    }

    private func medidas(alto: CGFloat = 655, ancho: CGFloat = 390, pie: CGFloat = 0, alReves: Bool = false) -> Acomodo.Medidas {
        .init(tamano: CGSize(width: ancho, height: alto), techo: 56, pie: pie, alReves: alReves)
    }

    @Test func cadaPastillaVaEnElPrimerRenglonDondeQuepa() {
        // La tercera sí cabe junto a la primera, aunque la segunda no.
        let renglones = Acomodo.renglones(pastillas(190, 205, 120, 150), ancho: 366)
        #expect(renglones.map { $0.map(\.ancho) } == [[190, 120], [205, 150]])
        // Una más ancha que la pantalla tiene su propio renglón.
        #expect(Acomodo.renglones(pastillas(500, 100), ancho: 366).count == 2)
    }

    @Test func losRenglonesQuedanCentradosYNoSeEnciman() throws {
        let a = Acomodo(pastillas(170, 126, 138, 200), en: medidas())
        let p = try ids.prefix(4).map { try #require(a.lugares[$0]) }
        #expect(p[0].y == p[1].y && p[2].y == p[3].y && p[2].y - p[0].y == 56)
        #expect((p[0].x - 85) + (p[1].x + 63) == 390)
        #expect(p[1].x - 63 - (p[0].x + 85) == Acomodo.espacio)
    }

    @Test func deDerechaAIzquierdaLaPrimeraVaALaDerecha() throws {
        let normal = Acomodo(pastillas(170, 126), en: medidas()), reves = Acomodo(pastillas(170, 126), en: medidas(alReves: true))
        for id in ids.prefix(2) {
            #expect(try #require(reves.lugares[id]).x == 390 - (try #require(normal.lugares[id]).x))
        }
    }

    /// Con pastillas de todos los anchos: de una a tres por fila, y las que caben con otra no se quedan solas.
    @Test(arguments: [375, 390, 402, 440] as [CGFloat]) func cadaFilaLlevaDeUnaATres(pantalla: CGFloat) {
        let media = Acomodo.pastillaMedia(pantalla), libre = pantalla - Acomodo.margen * 2
        var azar = Azar(semilla: 7)
        for _ in 0..<300 {
            let cuantas = Int.random(in: 1...20, using: &azar)
            let filas = Acomodo.renglones(ids.prefix(cuantas).map { ($0, .random(in: 96...libre, using: &azar)) }, ancho: libre)
            #expect(filas.flatMap { $0 }.count == cuantas && Set(filas.flatMap { $0 }.map(\.id)).count == cuantas)
            #expect(filas.allSatisfy { (1...3).contains($0.count) && $0.reduce(-Acomodo.espacio) { $0 + $1.ancho + Acomodo.espacio } <= libre + 0.01 })
            #expect(filas.count { $0.count == 1 && $0[0].ancho <= media } <= 1)
        }
    }

    @Test func laQueQuedaSolaRecibeCompania() {
        // La cuarta iría sola: la tercera baja con ella.
        let filas = Acomodo.renglones(pastillas(110, 110, 110, 170), ancho: 366)
        #expect(filas.map { $0.map(\.ancho) } == [[110, 110], [110, 170]])
    }

    @Test func masDeDosFilasPasanALaSiguientePagina() throws {
        let a = Acomodo(ids.prefix(6).map { ($0, 165) }, en: medidas())
        #expect(a.paginas == 2)
        #expect(ids.prefix(6).map { a.pagina[$0] } == [0, 0, 0, 0, 1, 1])
        // Misma estructura, una pantalla más a la derecha.
        for i in 0..<2 {
            let una = try #require(a.lugares[ids[i]]), otra = try #require(a.lugares[ids[i + 4]])
            #expect(otra == CGPoint(x: una.x + 390, y: una.y))
        }
        #expect(Acomodo(ids.prefix(4).map { ($0, 165) }, en: medidas()).paginas == 1)
        let reves = Acomodo(ids.prefix(6).map { ($0, 165) }, en: medidas(alReves: true))
        let quinta = try #require(reves.lugares[ids[4]])
        #expect(quinta.x < 0)
    }

    /// Haya muchas, una o ninguna, la esfera y la zona de las pendientes son las mismas.
    @Test func nadaSeMueveSegunLoQueFalte() {
        let llena = Acomodo(ids.map { ($0, 165) }, en: medidas(pie: 54))
        for cuantas in [0, 1, 2, 3, 5] {
            let a = Acomodo(ids.prefix(cuantas).map { ($0, 165) }, en: medidas(pie: 54))
            #expect(a.centro == llena.centro && a.escala == llena.escala && a.zona == llena.zona)
        }
    }

    /// Del iPhone más chico al más grande, de ninguna a veinte actividades, con letra normal y muy grande.
    @Test(arguments: [(375, 500), (390, 655), (402, 685), (440, 760)] as [(CGFloat, CGFloat)], [0, 1, 4, 8, 12, 20])
    func nadaQuedaEncimaDeLoDemas(pantalla: (ancho: CGFloat, alto: CGFloat), cuantas: Int) {
        for (pastilla, pie) in [(48, 54), (60, 54), (90, 80)] as [(CGFloat, CGFloat)] {
            var m = medidas(alto: pantalla.alto, ancho: pantalla.ancho, pie: pie)
            m.pastilla = pastilla
            let a = Acomodo(ids.prefix(cuantas).map { ($0, 165) }, en: m)
            #expect(a.lugares.count == cuantas)
            let radio = 78 * a.base * a.escala
            #expect(a.centro.y - radio >= m.techo)
            #expect(a.centro.y + radio <= a.zona.lowerBound)
            for lugar in a.lugares.values {
                #expect(lugar.y - pastilla / 2 >= a.zona.lowerBound - 0.01 && lugar.y + pastilla / 2 <= a.zona.upperBound + 0.01)
            }
            // Quedan libres los puntos, el botón y el aire sobre las pestañas.
            #expect(a.zona.upperBound <= pantalla.alto - Acomodo.sobreLaBarra - pie - Acomodo.puntos)
        }
    }
}

private struct Azar: RandomNumberGenerator {
    var semilla: UInt64
    init(semilla: UInt64) { self.semilla = semilla }
    mutating func next() -> UInt64 {
        semilla = semilla &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return semilla ^ (semilla >> 29)
    }
}

@MainActor
struct OrbitaTests {
    private let ids = (0..<12).map { _ in UUID() }
    private let orbita = Orbita()

    /// Las que van en `hechas` ya están; las demás, abajo.
    private func poner(_ cuantas: Int, hechas: Set<Int>, grupo: String = "tarde", quieta: Bool = false) {
        let piezas = (0..<cuantas).map { (id: ids[$0], ancho: CGFloat(160), hecha: hechas.contains($0)) }
        let acomodo = Acomodo(
            piezas.filter { !$0.hecha }.map { ($0.id, $0.ancho) },
            en: .init(tamano: CGSize(width: 390, height: 655), techo: 56)
        )
        orbita.poner(piezas, en: acomodo, pastilla: 48, grupo: grupo, quieta: quieta)
    }

    private func pasar(_ segundos: Double) {
        for _ in 0..<Int(segundos * 60) { orbita.paso(1 / 60) }
    }

    private func estado(_ i: Int) throws -> Orbita.Estado { try #require(orbita.estado(ids[i])) }

    @Test func alMarcarVuelaDeAbajoALaOrbitaYLlegaPorDelante() throws {
        poner(3, hechas: [])
        pasar(1)
        let abajo = try estado(0)
        #expect(abajo.ancho == 160 && abajo.texto == 1 && abajo.capa == Orbita.Capa.abajo)

        poner(3, hechas: [0])
        // Sale de donde estaba, sin brincar.
        #expect(try estado(0).lugar == abajo.lugar)
        pasar(0.2)
        #expect(try estado(0).capa == Orbita.Capa.vuelo)
        pasar(1.8)
        let arriba = try estado(0)
        #expect(arriba.ancho == Orbita.satelite && arriba.texto == 0)
        #expect(arriba.capa == Orbita.Capa.delante)
        #expect(abs(arriba.lugar.y - orbita.escena.centro.y) < 100)
        #expect(orbita.escena.luz > 0.3)
    }

    @Test func alDesmarcarRegresaASuLugar() throws {
        poner(3, hechas: [0, 1])
        pasar(1)
        poner(3, hechas: [1])
        pasar(3)
        let regreso = try estado(0), otra = try estado(2)
        #expect(regreso.ancho == 160 && regreso.texto == 1 && regreso.capa == Orbita.Capa.abajo)
        #expect(abs(regreso.lugar.y - otra.lugar.y) < 1 && abs(regreso.lugar.x - otra.lugar.x) > 160)
    }

    @Test func arrepentirseAMedioVueloNoBrinca() throws {
        poner(2, hechas: [])
        pasar(1)
        poner(2, hechas: [0])
        pasar(0.4)
        let antes = try estado(0).lugar
        poner(2, hechas: [])
        #expect(try estado(0).lugar == antes)
        pasar(3)
        #expect(try estado(0).texto == 1)
    }

    /// En una sola órbita nunca se tapan entre ellas, en ningún punto de la vuelta.
    @Test(arguments: 2...6) func lasHechasNoSeEnciman(cuantas: Int) throws {
        poner(cuantas, hechas: Set(0..<cuantas))
        pasar(3)
        for _ in 0..<60 {
            pasar(0.5)
            let lugares = try (0..<cuantas).map { try estado($0).lugar }
            for i in 0..<cuantas { for j in 0..<i {
                #expect(hypot(lugares[i].x - lugares[j].x, lugares[i].y - lugares[j].y) > 40)
            } }
        }
    }

    /// Con dos órbitas, aunque se crucen, siempre se distingue y se puede tocar cada una.
    @Test(arguments: 7...12) func enDosOrbitasTampocoSeEnciman(cuantas: Int) throws {
        poner(cuantas, hechas: Set(0..<cuantas))
        pasar(3)
        var cerca = CGFloat.infinity
        for _ in 0..<100 {
            pasar(0.2)
            let lugares = try (0..<cuantas).map { try estado($0).lugar }
            for i in 0..<cuantas { for j in 0..<i { cerca = min(cerca, hypot(lugares[i].x - lugares[j].x, lugares[i].y - lugares[j].y)) } }
        }
        #expect(cerca > 30, "Llegan a \(cerca)")
    }

    /// El ángulo de una que ya gira.
    private func angulo(_ i: Int, segunda: Bool = false) throws -> CGFloat {
        let e = orbita.escena, p = try estado(i).lugar, giro = Orbita.inclinacion * (segunda ? 1 : -1)
        let x = p.x - e.centro.x, y = p.y - e.centro.y
        return atan2((-x * sin(giro) + y * cos(giro)) / e.radios.height, (x * cos(giro) + y * sin(giro)) / e.radios.width)
    }

    /// Lleguen o se vayan otras, las que giran nunca se detienen ni van hacia atrás.
    @Test func elGiroEsContinuo() throws {
        var hechas: Set<Int> = [0]
        poner(6, hechas: hechas)
        pasar(1)
        let cuadro = 1.0 / 60, minimo = Orbita.rapidez * CGFloat(cuadro) * 0.99
        for cambio in [1, 2, 3, 1, 4, 5, 0, 1, 0] {
            hechas.formSymmetricDifference([cambio])
            poner(6, hechas: hechas)
            let siguen = hechas.subtracting([cambio])
            var antes = try siguen.map { try angulo($0) }
            // A veces sin dejar que termine de acomodarse.
            for _ in 0..<(cambio % 2 == 0 ? 200 : 40) {
                orbita.paso(cuadro)
                let ahora = try siguen.map { try angulo($0) }
                for (a, b) in zip(antes, ahora) {
                    let avance = (b - a + 4 * .pi).truncatingRemainder(dividingBy: 2 * .pi)
                    #expect(avance >= minimo && avance < 0.1)
                }
                antes = ahora
            }
            // Las que iban llegando terminan antes del siguiente cambio.
            pasar(1.4)
        }
    }

    @Test func sigueGirandoAunqueNadieToqueNada() throws {
        poner(2, hechas: [0])
        pasar(600)
        let antes = try angulo(0)
        pasar(1)
        let avance = (try angulo(0) - antes + 4 * .pi).truncatingRemainder(dividingBy: 2 * .pi)
        #expect(abs(avance - Orbita.rapidez) < 0.01)
    }

    @Test func seDeslizaALaOtraPaginaYDeRegreso() throws {
        poner(6, hechas: [])
        pasar(1)
        let x = try estado(0).lugar.x
        #expect(try estado(4).lugar.x > 390)
        orbita.jalarPagina(-100)
        #expect(abs(try estado(0).lugar.x - (x - 100)) < 0.01)
        orbita.soltarPagina(impulso: -300)
        #expect(abs(try estado(0).lugar.x - (x - 100)) < 0.01)
        pasar(1.5)
        #expect(orbita.paginaActual == 1)
        #expect(abs(try estado(4).lugar.x - x) < 1)
        // En la última cede poco y no pasa de ahí.
        orbita.jalarPagina(-200)
        #expect(orbita.escena.pagina < 1.2)
        orbita.soltarPagina(impulso: -900)
        #expect(orbita.paginaActual == 1)
        // Un jalón corto no cambia de página.
        orbita.jalarPagina(40)
        orbita.soltarPagina(impulso: 60)
        #expect(orbita.paginaActual == 1)
    }

    @Test func laPaginaSigueALoQueHay() throws {
        poner(6, hechas: [])
        orbita.irAPagina(1)
        pasar(1)
        // Al marcar las de la segunda página ya no hay segunda página.
        poner(6, hechas: [4, 5])
        #expect(orbita.paginaActual == 0)
        // La que regresa se muestra donde cae.
        pasar(2)
        poner(6, hechas: [4])
        #expect(orbita.paginaActual == 1)
        // Otro momento empieza por la primera.
        poner(6, hechas: [], grupo: "noche")
        #expect(orbita.paginaActual == 0 && orbita.escena.pagina == 0)
    }

    @Test func conMuchasHayUnaSegundaOrbita() {
        poner(6, hechas: Set(0..<6))
        #expect(orbita.escena.segunda == 0)
        poner(7, hechas: Set(0..<7))
        pasar(3)
        #expect(orbita.escena.segunda > 0.95)
    }

    @Test func conMenosMovimientoVaDirectoASuLugar() throws {
        poner(3, hechas: [], quieta: true)
        poner(3, hechas: [0], quieta: true)
        let lugar = try estado(0).lugar
        #expect(try estado(0).ancho == Orbita.satelite && orbita.escena.pulso == 0)
        orbita.avanzar(a: .now)
        orbita.avanzar(a: .now + 5)
        #expect(try estado(0).lugar == lugar)
    }

    @Test func otroMomentoEntraSinVolar() throws {
        poner(3, hechas: [])
        pasar(1)
        poner(3, hechas: [0, 1], grupo: "noche")
        #expect(try estado(0).ancho == Orbita.satelite && estado(0).opacidad == 0)
        pasar(1)
        #expect(try estado(2).opacidad == 1)
    }

    @Test func laMismaHoraNoAvanzaYUnaPausaNoBrinca() throws {
        poner(2, hechas: [0])
        let inicio = Date.now
        orbita.avanzar(a: inicio)
        orbita.avanzar(a: inicio + 0.02)
        let lugar = try estado(0).lugar
        orbita.avanzar(a: inicio + 0.02)
        #expect(try estado(0).lugar == lugar)
        orbita.avanzar(a: inicio + 600)
        #expect(abs(try estado(0).lugar.x - lugar.x) < 5)
    }

    /// Vaya a 120 o a 30 cuadros por segundo, la cola sale pareja y se borra sola.
    @Test(arguments: [120.0, 60, 30]) func laColaEsPareja(cuadros: Double) {
        poner(2, hechas: [])
        pasar(1)
        poner(2, hechas: [0])
        for _ in 0..<Int(cuadros * 0.35) { orbita.paso(1 / cuadros) }
        let cola = orbita.escena.cola
        #expect(cola.count > 20)
        for (a, b) in zip(cola, cola.dropFirst()) {
            #expect(hypot(a.lugar.x - b.lugar.x, a.lugar.y - b.lugar.y) < Orbita.pasoDeCola + 0.01)
            #expect(a.fuerza >= b.fuerza)
        }
        pasar(3)
        #expect(orbita.escena.cola.isEmpty)
    }

    @Test func soltarCercaDeLaEsferaSigueDesdeElDedo() throws {
        poner(2, hechas: [])
        pasar(1)
        orbita.agarrar(ids[0], CGSize(width: 20, height: -150))
        let dedo = try estado(0).lugar
        orbita.soltar(ids[0])
        poner(2, hechas: [0])
        #expect(try estado(0).lugar == dedo)
    }

    @Test(arguments: [
        // hecha, avance hacia abajo, impulso, cómo queda
        (false, -60, -60, true), (false, -59, -90, false), (false, -30, -200, true), (false, 200, 400, false),
        (true, 60, 60, false), (true, 30, 200, false), (true, -200, -400, true), (true, 40, 90, true),
        // Se arrepintió: regresa rápido.
        (false, -40, 300, false),
    ] as [(Bool, CGFloat, CGFloat, Bool)])
    func quedaSegunElGesto(hecha: Bool, avance: CGFloat, impulso: CGFloat, queda: Bool) {
        #expect(Orbita.resultado(hecha: hecha, avance: avance, impulso: impulso) == queda)
    }
}

@MainActor
struct ObjetosTests {
    @Test func cadaIconoTieneSuObjeto() {
        for nombre in Icono.allCases.map(\.objeto) + ["objeto-cena"] {
            #expect(UIImage(named: nombre) != nil, "Falta \(nombre)")
        }
    }

    @Test func laBurbujaSePuedeDibujar() async {
        await TallerDeBurbujas.comun.preparar()
        #expect(TallerDeBurbujas.comun.tuberia != nil)
    }

    @Test func deNocheLosCubiertosSonLaCena() {
        let hoy = Dia(clave: "2026-12-24")
        func objeto(_ nombre: String, _ icono: Icono?, _ momento: Momento) -> String {
            Actividad(nombre: nombre, icono: icono, momento: momento, orden: 0, frecuencia: .diario, hoy: hoy).objeto
        }
        #expect(objeto("Cenar", nil, .noche) == "objeto-cena")
        #expect(objeto("Comer", nil, .tarde) == "objeto-cubiertos")
        // Si se eligió a mano, se respeta.
        #expect(objeto("Cenar", .cubiertos, .noche) == "objeto-cubiertos")
    }
}
