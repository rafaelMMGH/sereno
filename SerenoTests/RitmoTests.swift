import Foundation
import SwiftData
import Testing
@testable import Sereno

struct NumeroDeDiaTests {
    @Test func coincideConElCalendario() {
        // Más de cuatro años seguidos, con un bisiesto y varios fines de año.
        var dia = Dia(clave: "2024-01-01")
        let inicio = dia.numeroDeDia
        for i in 0..<1600 {
            #expect(dia.numeroDeDia == inicio + i)
            #expect(Dia(numeroDeDia: inicio + i) == dia)
            #expect(FechaCivil.semana(inicio + i) == dia.diaDeSemana)
            dia = dia.sumando(1)
        }
        #expect(Dia(clave: "1970-01-01").numeroDeDia == 0)
        #expect(Dia(clave: "2100-03-01").numeroDeDia - Dia(clave: "2100-02-28").numeroDeDia == 1)
    }

    @Test func textos() {
        let f = FechaCivil(Dia(clave: "2026-09-05").numeroDeDia)
        #expect(f.completa == "5 sep 2026")
        #expect(f.nombreDelMes == "septiembre")
    }
}

struct CuentaTests {
    @Test func elCienYElCeroSonDeVerdad() {
        #expect(Cuenta().porCiento == nil)
        #expect(Cuenta(hechas: 299, tocaban: 300).porCiento == 99)
        #expect(Cuenta(hechas: 1, tocaban: 300).porCiento == 1)
        #expect(Cuenta(hechas: 7, tocaban: 7).porCiento == 100)
        #expect(Cuenta(hechas: 0, tocaban: 3).porCiento == 0)
        #expect(Cuenta(hechas: 2, tocaban: 3).porCiento == 67)
    }
}

@MainActor
struct RitmoTests {
    private let contenedor: ModelContainer
    private let diario: Diario
    /// Martes.
    private let hoy = Dia(clave: "2026-12-22")

    init() throws {
        contenedor = try Demostracion.vacio()
        diario = Diario(contexto: contenedor.mainContext)
    }

    /// Un hábito con sus marcas: el último carácter es ayer. Se creó el día del primero.
    @discardableResult
    private func habito(
        _ marcas: String, _ nombre: String = "Leer", _ momento: Momento = .noche, _ frecuencia: Frecuencia = .diario, hoyTambien: Bool = false
    ) throws -> Actividad {
        let a = try diario.agregar(nombre, momento: momento, frecuencia: frecuencia, hoy: hoy.sumando(-marcas.count))
        for (i, c) in marcas.enumerated() where c == "1" { try diario.marcar(a, hecha: true, en: hoy.sumando(i - marcas.count)) }
        if hoyTambien { try diario.marcar(a, hecha: true, en: hoy) }
        return a
    }

    private func registro(_ a: Actividad) -> Registro { Registro(a, hoy: hoy) }

    private func ritmo(_ rango: Rango, _ actividades: Actividad...) -> Ritmo {
        Ritmo(actividades.map(registro), rango: rango, hoy: hoy)
    }

    // MARK: Puntaje

    @Test func loQueFaltaHoySoloRestaEnDiario() throws {
        let a = try habito("111111")
        #expect(ritmo(.semana, a).puntaje == Cuenta(hechas: 6, tocaban: 6))
        #expect(ritmo(.mes, a).puntaje == Cuenta(hechas: 6, tocaban: 6))
        #expect(ritmo(.todo, a).puntaje == Cuenta(hechas: 6, tocaban: 6))
        #expect(ritmo(.dia, a).puntaje == Cuenta(hechas: 0, tocaban: 1))
        try diario.marcar(a, hecha: true, en: hoy)
        #expect(ritmo(.semana, a).puntaje == Cuenta(hechas: 7, tocaban: 7))
        #expect(ritmo(.dia, a).puntaje == Cuenta(hechas: 1, tocaban: 1))
    }

    @Test func noCuentaDescansosPausasNiLoDeAntes() throws {
        // Lunes, miércoles y viernes: en los siete días que terminan el martes 22 caen el 16, el 18 y el 21.
        let ejercicio = try habito("0000000000", "Ejercicio", .tarde, .algunosDias([.lunes, .miercoles, .viernes]))
        #expect(ritmo(.semana, ejercicio).puntaje == Cuenta(hechas: 0, tocaban: 3))
        // Hecho en su descanso: suma y no pasa del 100.
        try diario.marcar(ejercicio, hecha: true, en: Dia(clave: "2026-12-19"))
        #expect(ritmo(.semana, ejercicio).puntaje == Cuenta(hechas: 1, tocaban: 4))

        let nuevo = try habito("11", "Nuevo")
        #expect(ritmo(.mes, nuevo).puntaje == Cuenta(hechas: 2, tocaban: 2))

        let pausado = try habito("1111111111", "Pausado")
        try diario.pausar(pausado, hoy: hoy.sumando(-3), vuelve: hoy.sumando(-1))
        #expect(registro(pausado).toca(hoy.sumando(-2).numeroDeDia) == false)
        #expect(registro(pausado).toca(hoy.numeroDeDia))
    }

    @Test func unaPausaSinFechaOAlReves() throws {
        let a = try habito("0000")
        try diario.pausar(a, hoy: hoy.sumando(-1), vuelve: nil)
        #expect(ritmo(.semana, a).puntaje == Cuenta(hechas: 0, tocaban: 3))
        #expect(registro(a).enPausa == "En pausa")
        // Datos raros: vuelve antes de empezar. No debe cerrar la app.
        a.pausas = [Pausa(desde: "2026-12-20", vuelve: "2026-12-10")]
        #expect(ritmo(.semana, a).puntaje == Cuenta(hechas: 0, tocaban: 4))
    }

    @Test func frases() throws {
        #expect(ritmo(.semana).frase == "Empieza con lo primero que marques.")
        let manana = try habito("111111", "Bañarme", .manana), noche = try habito("101010")
        #expect(ritmo(.semana, manana, noche).frase == "Tus mañanas van por delante.")
        #expect(ritmo(.dia, manana, noche).frase == "Llevas 0 de 2 hábitos.")
        #expect(ritmo(.semana, noche).frase == "Hiciste 3 de 6 cosas.")
        let tarde = try habito("111111", "Comer", .tarde)
        #expect(ritmo(.semana, manana, tarde).frase == "Vas parejo todo el día.")
        let dejado = try habito("1" + String(repeating: "0", count: 12), "Dejado")
        #expect(ritmo(.semana, dejado).frase == "Retoma cuando quieras.")
        let descansa = try habito("111111", "Ejercicio", .tarde, .algunosDias([.lunes]))
        #expect(ritmo(.dia, descansa).frase == "Hoy no te toca nada.")
    }

    // MARK: Fechas y columnas

    @Test func fechasDeCadaRango() throws {
        let a = try habito(String(repeating: "1", count: 60))
        #expect(ritmo(.dia, a).fechas == "Martes 22 dic 2026")
        #expect(ritmo(.semana, a).fechas == "16 dic 2026 – 22 dic 2026")
        #expect(ritmo(.mes, a).fechas == "25 nov 2026 – 22 dic 2026")
        #expect(ritmo(.todo, a).fechas == "23 oct 2026 – 22 dic 2026")
        #expect(ritmo(.todo).fechas == "22 dic 2026")
    }

    @Test func columnasDeCadaRango() throws {
        let a = try habito(String(repeating: "1", count: 60)), b = try habito("111100", "Bañarme", .manana, hoyTambien: true)
        let semana = ritmo(.semana, a, b), r = semana.registros
        #expect(semana.columnas(r).map(\.rotulo) == ["X", "J", "V", "S", "D", "L", "Hoy"])
        #expect(semana.columnas(r)[0].nombre == "Miércoles 16")
        // La de hoy sí muestra lo que falta.
        #expect(semana.columnas(r)[6].cuenta == Cuenta(hechas: 1, tocaban: 2))
        #expect(!semana.columnas(r)[6].sinEmpezar)
        #expect(semana.columnas([r[0]])[6].sinEmpezar)

        let mes = ritmo(.mes, a, b).columnas(r)
        #expect(mes.map(\.rotulo) == ["25–1", "2–8", "9–15", "16–22"])
        #expect(mes[0].nombre == "Del 25 nov al 1 dic")
        #expect(mes[1].nombre == "Del 2 al 8 dic")
        #expect(mes.map(\.actual) == [false, false, false, true])

        let todo = ritmo(.todo, a, b).columnas(r)
        #expect(todo.map(\.rotulo) == ["Oct", "Nov", "Dic"])
        #expect(todo[1].cuenta == Cuenta(hechas: 30, tocaban: 30))

        let dia = ritmo(.dia, a, b).columnas(r)
        #expect(dia.map(\.rotulo) == ["Mañana", "Tarde", "Noche"])
        #expect(dia.map(\.cuenta) == [Cuenta(hechas: 1, tocaban: 1), Cuenta(), Cuenta(hechas: 0, tocaban: 1)])
    }

    @Test(arguments: [Rango.semana, .mes, .todo])
    func lasColumnasSumanElPuntaje(rango: Rango) throws {
        // Con hoy ya hecho no hay nada pendiente, y cada marca cae en una sola columna.
        let a = try habito(String(repeating: "1101", count: 30), hoyTambien: true)
        let ritmo = ritmo(rango, a)
        #expect(ritmo.columnas(ritmo.registros).reduce(Cuenta()) { $0 + $1.cuenta } == ritmo.puntaje)
    }

    @Test func todoSeAgrupaSegunCuantoHaya() throws {
        #expect(ritmo(.todo, try habito("", "Recién creado")).columnas([]).map(\.rotulo) == ["Hoy"])
        #expect(ritmo(.todo, try habito("111")).columnas([]).count == 4)
        // 20 días y hoy son tres semanas justas.
        let tres = ritmo(.todo, try habito(String(repeating: "1", count: 20)))
        #expect(tres.columnas(tres.registros).map(\.cuenta.tocaban) == [7, 7, 6])
        // Con uno menos, la primera empieza a medias.
        let corta = ritmo(.todo, try habito(String(repeating: "1", count: 14)))
        #expect(corta.columnas([]).map(\.rotulo) == ["8", "9–15", "16–22"])
        let largo = ritmo(.todo, try habito(String(repeating: "1", count: 400)))
        #expect(largo.columnas([]).count == 14)
        #expect(largo.columnas([]).first?.nombre == "Noviembre de 2025")
        #expect(largo.columnas([]).last?.nombre == "Diciembre")
    }

    @Test func unHabitoSoloVaEnBarrasConMuchosMeses() throws {
        let corto = try habito("111"), medio = try habito(String(repeating: "1", count: 20)), largo = try habito(String(repeating: "1", count: 60))
        #expect(ritmo(.dia, largo).forma(registro(largo)) == .uno)
        #expect(ritmo(.semana, largo).forma(registro(largo)) == .fichas)
        #expect(ritmo(.mes, largo).forma(registro(largo)) == .calendario)
        #expect(ritmo(.todo, largo).forma(registro(largo)) == .barras)
        #expect(ritmo(.todo, medio).forma(registro(medio)) == .calendario)
        #expect(ritmo(.todo, corto).forma(registro(corto)) == .fichas)
        #expect(ritmo(.mes, largo).diasSueltos(registro(largo)).count == 28)
        #expect(ritmo(.todo, corto).diasSueltos(registro(corto)).last == hoy.numeroDeDia)
    }

    // MARK: Destacados

    @Test func destacaElMasConstanteYElQueSube() throws {
        let perfecto = try habito(String(repeating: "1", count: 20), "Bañarme", .manana, hoyTambien: true)
        let sube = try habito("0000000" + "0010000" + "011111", "Leer")
        let ritmo = ritmo(.semana, sube, perfecto)
        let d = ritmo.destacados(ritmo.registros)
        #expect(d.map(\.registro.nombre) == ["Bañarme", "Leer"])
        #expect(d.map(\.dato) == ["7 de 7", "+4"])
        #expect(d.map(\.nota) == ["Más constante", "Va subiendo"])
        #expect(d[1].unidad == "días más")
    }

    @Test func loNuevoNoVaSubiendo() throws {
        let perfecto = try habito(String(repeating: "1", count: 20), "Bañarme", .manana)
        let nuevo = try habito("11110", "Nuevo")
        let ritmo = ritmo(.semana, perfecto, nuevo)
        #expect(ritmo.destacados(ritmo.registros).map(\.nota) == ["Más constante", "Muy constante"])
    }

    @Test func nadaQueDestacarSinMarcasEnPausaOEnUnDia() throws {
        let vacio = try habito("000000"), pausado = try habito("111111", "Pausado")
        try diario.pausar(pausado, hoy: hoy, vuelve: nil)
        for rango in Rango.allCases { #expect(ritmo(rango, vacio, pausado).destacados([registro(vacio), registro(pausado)]).isEmpty) }
        let bueno = try habito("111111", "Bueno")
        #expect(ritmo(.dia, bueno).destacados([registro(bueno)]).isEmpty)
        #expect(ritmo(.semana, bueno).destacados([registro(bueno)]).count == 1)
    }

    // MARK: Hora

    @Test func horaHabitualSoloSiSeRepite() {
        func a(_ hora: Int, _ minuto: Int) -> Date { hoy.fecha(hora: hora, minuto: minuto) }
        func texto(_ horas: [Date]) -> String? { Registro.horaHabitual(horas).map { Espera.aLas($0, Locale(identifier: "es_MX")) } }
        #expect(texto([a(8, 0), a(8, 5)]) == nil)
        #expect(texto([a(8, 1), a(8, 12), a(8, 30)]) == "a las 8:10")
        // Antes y después de la medianoche es la misma hora de la noche.
        #expect(texto([a(23, 50), a(0, 2), a(0, 14)]) == "a las 12:00")
        #expect(texto([a(7, 0), a(12, 0), a(17, 0), a(22, 0)]) == nil)
    }

    @Test func registroLeeLoGuardado() throws {
        let a = try habito("101", hoyTambien: false)
        // La misma marca hecha a la vez desde la app y un widget cuenta una sola.
        contenedor.mainContext.insert(Marca(dia: hoy.sumando(-1), actividad: a))
        let r = registro(a)
        #expect(r.veces == 2)
        #expect(r.inicio == hoy.sumando(-3).numeroDeDia)
        #expect(r.huella(hoy.sumando(-2).numeroDeDia) == .pendiente)
        #expect(r.huella(hoy.sumando(-4).numeroDeDia) == .descanso)
        #expect(r.objeto == "objeto-libro")
    }
}
