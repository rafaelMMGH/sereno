import Foundation
import SwiftUI
import Testing
@testable import Sereno

struct LunaTests {
    /// Lunas nuevas (0) y llenas (0.5), en hora universal.
    @Test(arguments: [
        ("2022-05-16T04:14:00Z", 0.5), ("2024-04-08T18:21:00Z", 0), ("2025-03-14T06:55:00Z", 0.5), ("2026-03-03T11:38:00Z", 0.5),
        ("2026-08-12T17:37:00Z", 0), ("2026-12-24T01:28:00Z", 0.5), ("2027-08-02T10:05:00Z", 0),
    ])
    func aciertaPorMenosDeUnaHora(fecha: String, fase: Double) throws {
        let lejos = abs(Luna.fase(try Date(fecha, strategy: .iso8601)) - fase)
        #expect(min(lejos, 1 - lejos) * 29.53 * 24 < 1)
    }

    @Test func siempreAvanza() {
        let inicio = Date(timeIntervalSince1970: 1_798_000_000)
        for hora in 0..<1500 {
            let antes = Luna.fase(inicio.addingTimeInterval(Double(hora) * 3600)), despues = Luna.fase(inicio.addingTimeInterval(Double(hora + 1) * 3600))
            #expect(despues > antes || (antes > 0.99 && despues < 0.01))
        }
    }

    @Test(arguments: [(0, 0), (0.06, 0), (0.07, 1), (0.25, 2), (0.5, 4), (0.75, 6), (0.93, 7), (0.97, 0), (1, 0)])
    func leTocaElDibujoMasCercano(fase: Double, dibujo: Int) {
        #expect(Luna.dibujo(fase) == dibujo)
    }

    @Test func enElSurSeVeAlReves() {
        #expect(Luna.alReves("AR") && Luna.alReves("CL"))
        #expect(!Luna.alReves("MX") && !Luna.alReves("ES") && !Luna.alReves(nil))
    }
}

struct PaisajeTests {
    static let todos: [Paisaje] = [false, true].flatMap { oscuro in
        [Momento.manana, .tarde].flatMap { momento in Clima.allCases.map { Paisaje(momento: momento, clima: $0, oscuro: oscuro) } }
    } + (0..<8).map { Paisaje(momento: .noche, fase: Double($0) / 8, oscuro: true) }

    @Test(arguments: todos) func tieneSusColoresYSusImagenes(paisaje: Paisaje) {
        #expect(paisaje.cielo.count == paisaje.paradas.count)
        #expect(paisaje.paradas.first == 0 && paisaje.paradas.last == 1 && paisaje.paradas == paisaje.paradas.sorted())
        #expect(UIImage(named: paisaje.icono) != nil, "Falta \(paisaje.icono)")
        #expect(UIImage(named: paisaje.astro) != nil, "Falta \(paisaje.astro)")
    }

    @Test func estanLasNubes() {
        for nombre in ["nube", "nube-dos", "nube-gris", "nube-plomo", "banco", "bruma", "gota", "copo", "rayo", "rayos"] {
            #expect(UIImage(named: nombre) != nil, "Falta \(nombre)")
        }
    }

    /// El título y los textos que van directo sobre el cielo, en un iPhone de 844 puntos de alto.
    @MainActor
    @Test(arguments: todos) func seLee(paisaje: Paisaje) {
        let traits = UITraitCollection(userInterfaceStyle: paisaje.oscuro ? .dark : .light)
        let titulo = UIColor(paisaje.titulo).resolvedColor(with: traits)
        // El título es grande y va en negritas.
        #expect(contraste(titulo, color(paisaje, en: 69.0 / 844)) >= 4)
        for y in [0.64, 0.70, 0.76] {
            #expect(contraste(UIColor(Tema.tinta).resolvedColor(with: traits), color(paisaje, en: y)) >= 4.5)
            #expect(contraste(UIColor(Tema.gris).resolvedColor(with: traits), color(paisaje, en: y)) >= 4.5)
        }
    }

    @Test func laNocheNoCambiaConElClima() {
        let despejada = Paisaje(momento: .noche, oscuro: true), conLluvia = Paisaje(momento: .noche, clima: .lluvia, oscuro: true)
        #expect(despejada.cielo == conLluvia.cielo && despejada.icono == conLluvia.icono && !conLluvia.cubierto)
        #expect(conLluvia.descripcion == "Luna llena")
    }

    private func color(_ paisaje: Paisaje, en y: Double) -> UIColor {
        let i = paisaje.paradas.lastIndex { $0 <= y }!, avance = (y - paisaje.paradas[i]) / (paisaje.paradas[i + 1] - paisaje.paradas[i])
        func parte(_ corre: UInt32) -> CGFloat {
            let a = Double(paisaje.cielo[i] >> corre & 0xFF), b = Double(paisaje.cielo[i + 1] >> corre & 0xFF)
            return (a + (b - a) * avance) / 255
        }
        return UIColor(red: parte(16), green: parte(8), blue: parte(0), alpha: 1)
    }

    private func contraste(_ a: UIColor, _ b: UIColor) -> Double {
        func brillo(_ color: UIColor) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
            color.getRed(&r, green: &g, blue: &b, alpha: nil)
            func lineal(_ c: CGFloat) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
            return 0.2126 * lineal(r) + 0.7152 * lineal(g) + 0.0722 * lineal(b)
        }
        let (x, y) = (brillo(a), brillo(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}

@MainActor
struct ClimaTests {
    private final class UbicacionFalsa: Ubicar {
        private let permiso: PermisoDeUbicacion
        var alCambiar: ((PermisoDeUbicacion) -> Void)?
        var pedidos = 0
        var empezo = false
        var falla = false

        init(_ permiso: PermisoDeUbicacion) { self.permiso = permiso }

        func empezar() {
            guard !empezo else { return }
            empezo = true
            alCambiar?(permiso)
        }

        func pedirPermiso() { pedidos += 1 }
        func lugar() async throws -> Lugar {
            if falla { throw URLError(.cancelled) }
            return Lugar(latitud: 19.4326, longitud: -99.1332)
        }
    }

    /// Un servicio de mentira que cuenta cuántas veces le preguntan.
    private final class Servicio: @unchecked Sendable {
        var codigo: Int? = 61
        var consultas: [URL] = []

        func bajar(_ url: URL) throws -> Data {
            consultas.append(url)
            guard let codigo else { throw URLError(.notConnectedToInternet) }
            return Data(#"{"current":{"time":"2026-12-25T10:00","weather_code":\#(codigo)}}"#.utf8)
        }
    }

    private final class Reloj {
        var hora = Date.distantPast
    }

    private let reloj = Reloj()
    private let guardado = UserDefaults(suiteName: "pruebas.\(UUID())")!
    private let servicio = Servicio()

    private func clima(_ ubicacion: UbicacionFalsa) -> ClimaDeTuZona {
        let servicio = servicio, reloj = reloj
        return ClimaDeTuZona(ubicacion: ubicacion, bajar: { try servicio.bajar($0) }, guardado: guardado, reloj: { reloj.hora })
    }

    private func alas(_ hora: Int, _ minuto: Int = 0) { reloj.hora = Dia(clave: "2026-12-25").fecha(hora: hora, minuto: minuto) }

    /// Lo que se puso a buscar solo, por un cambio de permiso, también termina.
    private func poner(_ clima: ClimaDeTuZona) async {
        for _ in 0..<20 { await Task.yield() }
        await clima.ponerAlDia()
        while clima.buscando { try? await Task.sleep(for: .milliseconds(2)) }
    }

    @Test func cadaCodigoTieneSuClima() {
        let esperados: [Clima: [Int]] = [
            .despejado: [0, 1], .parcial: [2], .nublado: [3], .niebla: [45, 48], .lluvia: [51, 57, 61, 67, 80, 82],
            .nieve: [71, 77, 85, 86], .tormenta: [95, 96, 99],
        ]
        for (clima, codigos) in esperados { for codigo in codigos { #expect(Clima(codigo: codigo) == clima) } }
        #expect(Clima(codigo: 42) == nil && Clima(codigo: -1) == nil)
    }

    @Test func soloDiceLaZonaAproximada() {
        let url = OpenMeteo.consulta(Lugar(latitud: 19.432608, longitud: -99.133209)).absoluteString
        #expect(url == "https://api.open-meteo.com/v1/forecast?latitude=19.4&longitude=-99.1&current=weather_code")
    }

    @Test func apagadoNoPreguntaNada() async {
        let ubicacion = UbicacionFalsa(.si), clima = clima(ubicacion)
        alas(10)
        await poner(clima)
        #expect(!clima.prendido && clima.vigente == nil && servicio.consultas.isEmpty && !ubicacion.empezo)
    }

    @Test func prenderloPideElPermisoUnaVez() async {
        let ubicacion = UbicacionFalsa(.falta), clima = clima(ubicacion)
        clima.prender(true)
        alas(10)
        await poner(clima)
        #expect(ubicacion.pedidos == 1 && servicio.consultas.isEmpty && clima.vigente == nil)
    }

    /// Al volver a abrir, el iPhone ya olvidó el permiso: se apaga en vez de preguntar otra vez.
    @Test func permitirUnaVezDuraEsaVez() async {
        let ubicacion = UbicacionFalsa(.falta), primero = clima(ubicacion)
        primero.prender(true)
        #expect(primero.prendido && ubicacion.pedidos == 1)
        ubicacion.alCambiar?(.si)
        alas(10)
        await poner(primero)
        #expect(primero.vigente == .lluvia)
        let otra = UbicacionFalsa(.falta), despues = clima(otra)
        #expect(!despues.prendido && despues.vigente == nil && otra.pedidos == 0)
    }

    @Test func sinPermisoQuedaElDibujoDeSiempre() async {
        guardado.set(true, forKey: ClimaDeTuZona.clave)
        let ubicacion = UbicacionFalsa(.si), clima = clima(ubicacion)
        alas(10)
        await poner(clima)
        #expect(clima.vigente == .lluvia)
        ubicacion.alCambiar?(.no)
        #expect(clima.permiso == .no && clima.vigente == nil)
    }

    @Test func preguntaCadaMediaHoraYNoDeNoche() async {
        guardado.set(true, forKey: ClimaDeTuZona.clave)
        let clima = clima(UbicacionFalsa(.si))
        alas(10)
        await poner(clima)
        alas(10, 29)
        await poner(clima)
        #expect(servicio.consultas.count == 1)
        servicio.codigo = 3
        alas(10, 31)
        await poner(clima)
        #expect(servicio.consultas.count == 2 && clima.vigente == .nublado)
        alas(21)
        await poner(clima)
        #expect(servicio.consultas.count == 2)
    }

    @Test func sinConexionSirveDosHorasYLuegoSeOlvida() async {
        guardado.set(true, forKey: ClimaDeTuZona.clave)
        let primero = clima(UbicacionFalsa(.si))
        alas(8)
        await poner(primero)
        servicio.codigo = nil
        // Se cerró y se volvió a abrir.
        let clima = clima(UbicacionFalsa(.si))
        alas(9, 30)
        await poner(clima)
        #expect(clima.vigente == .lluvia)
        alas(10, 1)
        await poner(clima)
        #expect(clima.vigente == nil)
    }

    @Test func unaRespuestaRaraOSinUbicacionNoCambiaNada() async {
        guardado.set(true, forKey: ClimaDeTuZona.clave)
        let ubicacion = UbicacionFalsa(.si), clima = clima(ubicacion)
        servicio.codigo = 42
        alas(10)
        await poner(clima)
        #expect(clima.vigente == nil)
        let antes = servicio.consultas.count
        ubicacion.falla = true
        servicio.codigo = 0
        alas(10)
        await poner(clima)
        #expect(clima.vigente == nil && servicio.consultas.count == antes)
    }

    @Test func alApagarloSeOlvida() async {
        guardado.set(true, forKey: ClimaDeTuZona.clave)
        let clima = clima(UbicacionFalsa(.si))
        alas(10)
        await poner(clima)
        clima.prender(false)
        #expect(clima.vigente == nil)
        #expect(guardado.data(forKey: ClimaDeTuZona.clave + ".lectura") == nil)
    }
}
