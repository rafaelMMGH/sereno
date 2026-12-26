import SwiftUI

/// Lo que pinta Hoy: el momento del día y, si se sabe, el clima y la fase de la luna.
struct Paisaje: Hashable {
    var momento: Momento
    var clima = Clima.despejado
    /// Como en `Luna.fase`, ya del lado que se ve desde aquí.
    var fase = 0.5
    /// De noche siempre; de día, cuando el tema es oscuro.
    var oscuro = false

    /// El clima solo cambia el momento en curso: de los otros no se sabe.
    @MainActor
    static func deHoy(_ momento: Momento, tema: ColorScheme, ahora: Date = .now) -> Paisaje {
        // En pasos de seis horas, para no volver a dibujarla a cada instante.
        let fase = (Luna.fase(ahora) * 120).rounded() / 120
        var paisaje = Paisaje(
            momento: momento,
            fase: Luna.alReves(Locale.current.region?.identifier) ? 1 - fase : fase,
            oscuro: momento == .noche || tema == .dark
        )
        if momento != .noche, momento == .actual(ahora), let clima = ClimaDeTuZona.comun.vigente { paisaje.clima = clima }
        #if DEBUG
        Demostracion.retocar(&paisaje)
        #endif
        return paisaje
    }

    /// Las nubes tapan el sol.
    var cubierto: Bool { momento != .noche && clima != .despejado && clima != .parcial }

    /// El dibujo de su pastilla.
    var icono: String {
        switch (momento, clima) {
        case (.noche, _): "luna-\(Luna.dibujo(fase))"
        case (.manana, .despejado): "cielo-amanecer"
        case (.tarde, .despejado): "cielo-sol"
        case (_, .parcial): "cielo-parcial-\(momento.rawValue)"
        default: "cielo-\(clima.rawValue)"
        }
    }

    /// La imagen de la burbuja mientras Metal se prepara, o si no se puede usar.
    var astro: String { momento == .noche ? icono : cubierto ? "sol-palido" : "sol-\(momento.rawValue)" }

    /// Lo que se dice a quien no ve la pantalla.
    var descripcion: String? {
        if momento == .noche { return Luna.nombres[Luna.dibujo(fase)] }
        return clima == .despejado ? nil : clima.nombre
    }

    // MARK: - El cielo

    /// Dónde va cada color de `cielo`, de arriba a abajo.
    var paradas: [Double] {
        switch momento {
        case .manana: [0, 0.16, 0.32, 0.48, 0.62, 1]
        case .tarde: [0, 0.18, 0.36, 0.50, 0.64, 0.82, 1]
        case .noche: [0, 0.26, 0.50, 0.72, 1]
        }
    }

    var cielo: [UInt32] {
        switch (momento, oscuro, clima) {
        case (.noche, _, _): [0x050817, 0x0A102B, 0x111A3D, 0x141B38, 0x141829]
        case (.manana, false, .despejado): [0x6CB8F8, 0x92CCFB, 0xBDE0FD, 0xE2F1FF, 0xFFFFFF, 0xFFFFFF]
        case (.manana, false, .parcial): [0x79B4E7, 0x9DCAEF, 0xC4DFF5, 0xE5F0FA, 0xFDFEFF, 0xFFFFFF]
        case (.manana, false, .nublado): [0x9BB0C6, 0xB4C5D6, 0xCEDAE5, 0xE8EEF4, 0xF6F8FB, 0xF8FAFC]
        case (.manana, false, .niebla): [0xB7C3CE, 0xCAD3DB, 0xDDE3E8, 0xECEFF2, 0xF6F7F9, 0xF8F9FA]
        case (.manana, false, .lluvia): [0x7C95AF, 0x96ACC2, 0xB8C8D7, 0xD9E2EA, 0xEDF1F6, 0xF1F5F8]
        case (.manana, false, .tormenta): [0x48557A, 0x646F92, 0x939CB6, 0xC6CCDA, 0xE4E8EF, 0xEBEEF3]
        case (.manana, false, .nieve): [0xA6C2DE, 0xC0D5E9, 0xDAE7F3, 0xEEF4FA, 0xFCFDFF, 0xFFFFFF]
        case (.tarde, false, .despejado): [0x1F7BEE, 0x479BF6, 0x8EC5FB, 0xDCEBF7, 0xFFF1D8, 0xFFE2B0, 0xFFCF97]
        case (.tarde, false, .parcial): [0x3D8AE2, 0x68A7ED, 0xA1CAF2, 0xDDE8F0, 0xFAECD2, 0xF9DBAC, 0xF6C792]
        case (.tarde, false, .nublado): [0x7B9ABE, 0x9AB2CD, 0xC0CDDB, 0xE1E5E8, 0xF1ECE4, 0xF4E7D3, 0xF3DCBE]
        case (.tarde, false, .niebla): [0xABB9C7, 0xC1CBD4, 0xD8DDE0, 0xE8E8E4, 0xF1EBE1, 0xEEE2D1, 0xEADAC4]
        case (.tarde, false, .lluvia): [0x6482A5, 0x829BB7, 0xABBCCC, 0xD5DAE0, 0xE8E5E1, 0xECE0D0, 0xEAD5BC]
        case (.tarde, false, .tormenta): [0x3E4A6F, 0x5B6789, 0x8A92AA, 0xC6CAD6, 0xE8E5E6, 0xEEE5DB, 0xEBD9C6]
        case (.tarde, false, .nieve): [0x8CB1D9, 0xACC7E3, 0xCDDEEE, 0xE7ECF0, 0xF4EDE2, 0xF1E3CF, 0xEED9BD]
        // Con el tema oscuro, el mismo cielo atenuado. Con nubes pierde color.
        case (.manana, true, .despejado): [0x1E5080, 0x1B4269, 0x1A3353, 0x18253F, 0x141829, 0x141829]
        case (.manana, true, .parcial): [0x2A4E75, 0x254161, 0x21344E, 0x1C273C, 0x171B29, 0x171B29]
        case (.manana, true, .tormenta): [0x263852, 0x213046, 0x1D273B, 0x182030, 0x141826, 0x141826]
        case (.manana, true, _): [0x344D6D, 0x2D415B, 0x263449, 0x1F2839, 0x191D29, 0x191D29]
        case (.tarde, true, .despejado): [0x0F3F8E, 0x17387A, 0x1E305D, 0x2A2D52, 0x3B3350, 0x3D3247, 0x33293F]
        case (.tarde, true, .parcial): [0x1E407B, 0x21396B, 0x233154, 0x2B2F4C, 0x38354E, 0x393447, 0x302B3F]
        case (.tarde, true, .tormenta): [0x203051, 0x1F2B48, 0x1E263D, 0x202539, 0x27293D, 0x27293A, 0x212334]
        case (.tarde, true, _): [0x2A416B, 0x293A5E, 0x28324D, 0x2B3147, 0x35374C, 0x363648, 0x2D2D3E]
        }
    }

    /// «Hoy», arriba: oscuro sobre los cielos claros.
    var titulo: Color { oscuro || clima == .tormenta ? .white : Color(hex: 0x15203A) }

    var orbita: Color {
        if oscuro { return Color(hex: 0xBED4FF).opacity(0.62) }
        return momento == .tarde ? .white.opacity(0.95) : Color(hex: 0x3878DC).opacity(0.42)
    }

    /// La luz alrededor del sol o de la luna.
    var halo: Gradient {
        func luz(_ dentro: (UInt32, Double, Double), _ medio: (UInt32, Double, Double)) -> Gradient {
            Gradient(stops: [
                .init(color: Color(hex: dentro.0).opacity(dentro.1), location: dentro.2),
                .init(color: Color(hex: medio.0).opacity(medio.1), location: medio.2),
                .init(color: Color(hex: medio.0).opacity(0), location: 1),
            ])
        }
        if momento == .noche {
            // Mientras más llena, más alumbra.
            let llena = (1 - cos(2 * .pi * fase)) / 2
            return luz((0x96B2FF, 0.16 + 0.34 * llena, 0.40), (0x6E8CF0, 0.05 + 0.13 * llena, 0.66))
        }
        if cubierto { return luz((0xFFFFFF, oscuro ? 0.24 : 0.7, 0.42), (0xFFFFFF, oscuro ? 0.1 : 0.3, 0.62)) }
        return switch (momento, oscuro) {
        case (.manana, false): luz((0xFFDEB8, 0.95, 0.46), (0xFFF0DE, 0.62, 0.62))
        case (.manana, true): luz((0xFFB078, 0.50, 0.44), (0xFFA06E, 0.18, 0.64))
        case (_, false): luz((0xFFE282, 0.95, 0.42), (0xFFDE8C, 0.45, 0.62))
        case (_, true): luz((0xFFBE50, 0.55, 0.44), (0xFFAA46, 0.20, 0.64))
        }
    }
}

/// Una lista de números que se puede animar.
struct Numeros: VectorArithmetic {
    var lista: [Double]

    static var zero: Numeros { Numeros(lista: []) }

    static func + (a: Numeros, b: Numeros) -> Numeros { juntar(a, b, +) }
    static func - (a: Numeros, b: Numeros) -> Numeros { juntar(a, b, -) }

    /// La lista vacía es puros ceros.
    private static func juntar(_ a: Numeros, _ b: Numeros, _ hacer: (Double, Double) -> Double) -> Numeros {
        Numeros(lista: (0..<max(a.lista.count, b.lista.count)).map {
            hacer($0 < a.lista.count ? a.lista[$0] : 0, $0 < b.lista.count ? b.lista[$0] : 0)
        })
    }

    mutating func scale(by cuanto: Double) { for i in lista.indices { lista[i] *= cuanto } }
    var magnitudeSquared: Double { lista.reduce(0) { $0 + $1 * $1 } }
}
