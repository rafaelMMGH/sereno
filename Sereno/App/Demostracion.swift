#if DEBUG
import Foundation
import SwiftData

/// Los datos de ejemplo del diseño, solo en memoria: para vistas previas y capturas.
@MainActor
enum Demostracion {
    /// Seis días antes de hoy, del más antiguo a ayer.
    private static let historial: [Momento: [String]] = [
        .manana: ["111111", "111111", "110111", "111111", "010110"],
        .tarde: ["111111", "101001", "111011", "001010"],
        .noche: ["111101", "011001", "111111", "111101"],
    ]
    /// «Leer» desde el 12 de octubre, para la pantalla del hábito.
    private static let leer = "10100000101000101001011010000110110110110010111101110110111101011111101"
    private static let hechasHoy: [Momento: Int] = [.manana: 2, .tarde: 2, .noche: 1]

    /// Con `-momento noche` abre ahí, sea la hora que sea.
    static var momento: Momento? { UserDefaults.standard.string(forKey: "momento").flatMap(Momento.init) }

    /// Con `-encima semana` o `-encima avisos` se abre esa hoja; con `-conResumen`, su aviso ya está prendido.
    static var encima: Encima? {
        guard ProcessInfo.processInfo.arguments.contains("-demostracion") else { return nil }
        return switch UserDefaults.standard.string(forKey: "encima") {
        case "semana": .semana(Semana.lunesPorVer(.hoy()))
        case "avisos": .avisos
        default: nil
        }
    }

    /// Con `-ritmo si` abre en Ritmo; `-rango mes`, `-etapa noche` y `-habito Leer` eligen qué se ve.
    static var enRitmo: Bool { UserDefaults.standard.string(forKey: "ritmo") != nil }
    static var rango: Rango? { UserDefaults.standard.string(forKey: "rango").flatMap(Rango.init) }
    static var etapa: Momento? { UserDefaults.standard.string(forKey: "etapa").flatMap(Momento.init) }
    static var habito: String? { UserDefaults.standard.string(forKey: "habito") }

    /// Con `-clima lluvia` o `-fase 0.25` se ve ese cielo, sin preguntar nada.
    static func retocar(_ paisaje: inout Paisaje) {
        if paisaje.momento != .noche, let clima = UserDefaults.standard.string(forKey: "clima").flatMap(Clima.init) { paisaje.clima = clima }
        if UserDefaults.standard.object(forKey: "fase") != nil { paisaje.fase = UserDefaults.standard.double(forKey: "fase") }
    }

    static func vacio() throws -> ModelContainer {
        try ModelContainer(
            for: Actividad.self, Marca.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private static let carpetaDeCopias = FileManager.default.temporaryDirectory.appending(path: "copias-\(UUID())")

    /// Cinco copias de ejemplo, fuera de las de verdad.
    static func copias(_ contenedor: ModelContainer) -> Copias {
        let copias = Copias(carpeta: carpetaDeCopias)
        if copias.todas.isEmpty {
            try? FileManager.default.createDirectory(at: carpetaDeCopias, withIntermediateDirectories: true)
            for atras in 0..<Copias.cuantas { try? guardar(contenedor, en: carpetaDeCopias.appending(path: "\(Dia.hoy().sumando(-atras).clave).copia")) }
        }
        return copias
    }

    /// Lo que está en memoria, a un archivo.
    static func guardar(_ contenedor: ModelContainer, en archivo: URL) throws {
        let paso = archivo.appendingPathExtension("paso")
        defer { for cola in ["", "-wal", "-shm"] { try? FileManager.default.removeItem(atPath: paso.path + cola) } }
        let destino = try Deposito.contenedor(paso)
        try Diario(contexto: destino.mainContext).reemplazar(con: contenedor.mainContext)
        try withExtendedLifetime(destino) { try Copias.copiar(de: paso, a: archivo) }
    }

    private static func ejemplo(_ espanol: String, _ ingles: String) -> String { Idioma.actual == .espanol ? espanol : ingles }

    static func contenedor(idea: Idea.Clase? = UserDefaults.standard.string(forKey: "idea").flatMap(Idea.Clase.init)) throws -> ModelContainer {
        let contenedor = try vacio()
        let contexto = contenedor.mainContext
        let diario = Diario(contexto: contexto)
        let hoy = Dia.hoy()
        try diario.sembrarSiVacio(hoy: hoy)
        for actividad in try contexto.fetch(FetchDescriptor<Actividad>()) {
            var dias = historial[actividad.momento]![actividad.orden]
            if actividad.icono == .libro { dias = leer }
            if actividad.icono == .cama { dias = String(repeating: "1", count: 40) }
            for (i, d) in dias.enumerated() where d == "1" {
                contexto.insert(Marca(dia: hoy.sumando(i - dias.count), actividad: actividad))
            }
            if actividad.orden < hechasHoy[actividad.momento]! {
                contexto.insert(Marca(dia: hoy, actividad: actividad))
            }
        }
        let todas = try contexto.fetch(FetchDescriptor<Actividad>())
        for actividad in todas { actividad.creadaEl = actividad.inicio.clave }
        todas.first { $0.icono == .libro }?.despuesDe = todas.first { $0.icono == .cepillo && $0.momento == .noche }?.id
        try diario.agregar(ejemplo("Comprar pan", "Buy bread"), momento: .manana, frecuencia: .soloHoy, hoy: hoy)
        try diario.agregar(ejemplo("Llamar a mamá", "Call Mom"), momento: .tarde, frecuencia: .soloHoy, hoy: hoy)
        if UserDefaults.standard.string(forKey: "caso") == "historia" { try conHistoria(diario, hoy) }
        if UserDefaults.standard.string(forKey: "caso") == "cuentas" { try conCuentas(diario, hoy) }
        if let idea { try conIdea(idea, diario, hoy) }
        if UserDefaults.standard.string(forKey: "caso") == "tranquila" {
            // Una semana floja: solo queda una de cada cuatro marcas.
            for (i, marca) in try contexto.fetch(FetchDescriptor<Marca>(sortBy: [SortDescriptor(\.dia)])).enumerated() where i % 4 > 0 { contexto.delete(marca) }
        }
        // Con `-caso primerDia`: los mismos hábitos, recién creados y sin marcas.
        if UserDefaults.standard.string(forKey: "caso") == "primerDia" {
            for vieja in try contenedor.mainContext.fetch(FetchDescriptor<Actividad>(sortBy: [SortDescriptor(\.orden)])) {
                if vieja.esHabito { try diario.agregar(vieja.nombre, momento: vieja.momento, frecuencia: .diario, hoy: hoy) }
                contenedor.mainContext.delete(vieja)
            }
        }
        try exagerar(UserDefaults.standard.string(forKey: "caso"), diario, hoy)
        return contenedor
    }

    /// Con `-caso historia`: 17 hábitos y más de seis meses de marcas con su hora, para ver Ritmo lleno. `-dias 420` da más de un año.
    private static func conHistoria(_ diario: Diario, _ hoy: Dia) throws {
        let contexto = diario.contexto
        try diario.agregar(ejemplo("Tomar vitaminas", "Take vitamins"), momento: .manana, frecuencia: .diario, hoy: hoy)
        try diario.agregar(ejemplo("Hacer ejercicio", "Work out"), momento: .tarde, frecuencia: .algunosDias([.lunes, .miercoles, .viernes]), hoy: hoy)
        try diario.agregar(ejemplo("Regar las plantas", "Water the plants"), momento: .noche, frecuencia: .algunosDias([.jueves, .domingo]), hoy: hoy)
        try diario.agregar(ejemplo("Dormir temprano", "Sleep early"), momento: .noche, frecuencia: .diario, hoy: hoy)
        let dias = max(UserDefaults.standard.integer(forKey: "dias"), 200)
        var semilla: UInt32 = 11
        func azar() -> Double {
            semilla = semilla &* 1_664_525 &+ 1_013_904_223
            return Double(semilla >> 8) / Double(1 << 24)
        }
        for (i, actividad) in try contexto.fetch(FetchDescriptor<Actividad>()).filter(\.esHabito).sorted(by: { ($0.momento.rawValue, $0.orden) < ($1.momento.rawValue, $1.orden) }).enumerated() {
            for marca in actividad.marcas where marca.dia != hoy.clave { contexto.delete(marca) }
            let largo = i % 4 == 3 ? 90 : dias, base = 0.45 + 0.07 * Double(i % 6)
            let hora = actividad.momento == .manana ? 7 : actividad.momento == .tarde ? 14 : 21
            for atras in 1...largo where azar() < base + 0.25 * Double(largo - atras) / Double(largo) {
                let dia = hoy.sumando(-atras)
                guard actividad.toca(dia) else { continue }
                let cuando = dia.fecha(hora: hora + actividad.orden % 3, minuto: Int(azar() * 40) + 10)
                contexto.insert(Marca(dia: dia, actividad: actividad, cuando: cuando))
            }
            actividad.creadaEl = hoy.sumando(-largo).clave
            if actividad.icono == .estirar { try diario.pausar(actividad, hoy: hoy, vuelve: hoy.sumando(4)) }
        }
    }

    /// Con `-caso cuentas`: agua seis veces al día y ejercicio tres veces por semana, con nueve semanas de marcas.
    private static func conCuentas(_ diario: Diario, _ hoy: Dia) throws {
        let desde = hoy.lunes.sumando(-63)
        for vieja in try diario.contexto.fetch(FetchDescriptor<Actividad>()) where vieja.icono == .vaso { try diario.quitar(vieja) }
        let agua = try diario.agregar(ejemplo("Tomar agua", "Drink water"), momento: nil, frecuencia: .diario, vecesAlDia: 6, hoy: desde)
        let ejercicio = try diario.agregar(ejemplo("Hacer ejercicio", "Work out"), momento: .manana, frecuencia: .porSemana(3), hoy: desde)
        var i = 0
        for dia in (0...).lazy.map(desde.sumando).prefix(while: { $0 < hoy }) {
            try diario.anotar(agua, cuantas: [6, 6, 3, 6, 5, 6, 2][i % 7], en: dia)
            if [0, 2, 4, 7, 9, 15, 17, 19].contains(i % 21) { try diario.marcar(ejercicio, hecha: true, en: dia) }
            i += 1
        }
        try diario.anotar(agua, cuantas: 2, en: hoy)
    }

    /// Con `-idea momento`, `veces`, `porSemana`, `despues`, `pausar` o `nueva`: seis semanas en las que sale esa sugerencia.
    private static func conIdea(_ clase: Idea.Clase, _ diario: Diario, _ hoy: Dia) throws {
        let contexto = diario.contexto, desde = hoy.lunes.sumando(-63)
        let todas = try contexto.fetch(FetchDescriptor<Actividad>()).filter(\.esHabito)
        func una(_ icono: Icono, _ momento: Momento) -> Actividad { todas.first { $0.icono == icono && $0.momento == momento }! }
        func llenar(_ actividad: Actividad, _ hora: Double, _ cuando: (Int) -> Bool) {
            for marca in actividad.marcas { contexto.delete(marca) }
            actividad.marcas = []
            actividad.creadaEl = desde.clave
            for i in 0..<(hoy.numeroDeDia - desde.numeroDeDia) where cuando(i) {
                let dia = desde.sumando(i), corrida = Double([0, 25, 10, 40, 5, 15, 30][i % 7]) / 60 + hora
                contexto.insert(Marca(dia: dia, actividad: actividad, cuando: dia.fecha(hora: Int(corrida) % 24, minuto: Int(corrida * 60) % 60)))
            }
        }
        for (i, actividad) in todas.enumerated() {
            let base = actividad.momento == .manana ? 7.0 : actividad.momento == .tarde ? 14 : 20
            llenar(actividad, base + 0.6 * Double(actividad.orden)) { ($0 * 7 + i * 3) % 10 < 7 }
        }
        switch clase {
        case .momento:
            let caminar = una(.caminar, .tarde)
            llenar(caminar, 20.5) { $0 % 4 != 3 }
            for (i, marca) in caminar.marcas.sorted(by: { $0.dia > $1.dia }).enumerated() where [2, 6, 9].contains(i) {
                marca.cuando = Dia(clave: marca.dia).fecha(hora: 17, minuto: i * 5)
            }
        case .veces:
            let vaso = todas.first { $0.icono == .vaso }!
            vaso.vecesAlDia = 6
            llenar(vaso, 11) { _ in true }
            for (i, marca) in vaso.marcas.enumerated() { (marca.meta, marca.cuantas) = (6, [4, 5, 4, 6, 4, 3, 5][i % 7]) }
        case .porSemana: llenar(una(.estirar, .tarde), 18) { [0, 2, 4, 8, 11, 13, 14, 16, 18, 20].contains($0 % 21) }
        case .despues:
            let cepillo = una(.cepillo, .noche), leer = una(.libro, .noche)
            leer.despuesDe = nil
            (cepillo.orden, leer.orden) = (0, 3)
            for (i, otra) in todas.filter({ $0.momento == .noche && $0.id != cepillo.id && $0.id != leer.id }).enumerated() { otra.orden = i + 1 }
            llenar(cepillo, 21) { _ in true }
            llenar(leer, 21) { $0 % 3 != 1 }
            for (i, marca) in leer.marcas.sorted(by: { $0.dia > $1.dia }).enumerated() { marca.cuando? += i % 5 == 4 ? 3600 : 540 }
        case .pausar: llenar(una(.camisa, .noche), 21) { $0 < 40 && $0 % 3 != 1 }
        case .nueva: llenar(una(.cama, .manana), 7) { $0 % 20 != 19 }
        }
    }

    /// Con `-caso muchas`, `llenas`, `lista` o `sinNada`: la noche en sus extremos, para revisar que todo quepa.
    private static func exagerar(_ caso: String?, _ diario: Diario, _ hoy: Dia) throws {
        let contexto = diario.contexto
        if caso == "muchas" || caso == "llenas" {
            for nombre in ["Sacar la basura", "Regar las plantas", "Estirar", "Tomar la pastilla", "Escribir tres cosas buenas del día", "Dejar listo el café", "Caminar", "Yoga"] {
                try diario.agregar(nombre, momento: .noche, frecuencia: .diario, hoy: hoy)
            }
        }
        for actividad in try contexto.fetch(FetchDescriptor<Actividad>()) where actividad.momento == .noche {
            switch caso {
            case "llenas" where actividad.orden < 9 && !actividad.hecha(hoy), "lista" where !actividad.hecha(hoy):
                contexto.insert(Marca(dia: hoy, actividad: actividad))
            case "sinNada": contexto.delete(actividad)
            default: break
            }
        }
    }
}

extension Diario {
    /// Todo lo que ofrece la bienvenida, sin historial.
    func sembrarSiVacio(hoy: Dia) throws {
        guard try contexto.fetchCount(FetchDescriptor<Actividad>()) == 0 else { return }
        var todo = Eleccion()
        for momento in Momento.allCases {
            for nombre in todo.opciones(momento) { todo.alternar(nombre, en: momento) }
        }
        try empezar(con: todo, hoy: hoy)
    }
}
#endif
