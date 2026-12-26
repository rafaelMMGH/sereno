import Foundation

/// La fase de la luna, calculada en el teléfono: no necesita internet ni permisos.
enum Luna {
    /// De 0 a 1: 0 es luna nueva, 0.25 cuarto creciente, 0.5 llena y 0.75 cuarto menguante.
    /// Es cuánto se ha separado la luna del sol, con los términos que más pesan (Meeus, «Astronomical Algorithms»).
    static func fase(_ fecha: Date) -> Double {
        let t = (fecha.timeIntervalSince1970 / 86400 + 2_440_587.5 - 2_451_545) / 36525
        func seno(_ grados: Double) -> Double { sin(grados * .pi / 180) }
        let d = 297.8501921 + 445_267.1114034 * t - 0.0018819 * t * t
        let sol = 357.5291092 + 35_999.0502909 * t
        let luna = 134.9633964 + 477_198.8675055 * t + 0.0087414 * t * t
        let nodo = 93.2720950 + 483_202.0175233 * t
        let angulo = d + 6.289 * seno(luna) - 2.100 * seno(sol) + 1.274 * seno(2 * d - luna)
            + 0.658 * seno(2 * d) + 0.214 * seno(2 * luna) - 0.114 * seno(2 * nodo) + 0.110 * seno(d)
        let vueltas = angulo / 360
        return vueltas - vueltas.rounded(.down)
    }

    /// Cuál de los ocho dibujos le toca.
    static func dibujo(_ fase: Double) -> Int { Int((fase * 8).rounded()) % 8 }

    static let nombres = [
        String(localized: "Luna nueva"), String(localized: "Luna creciente"),
        String(localized: "Cuarto creciente"), String(localized: "Creciente gibosa"),
        String(localized: "Luna llena"), String(localized: "Menguante gibosa"),
        String(localized: "Cuarto menguante"), String(localized: "Luna menguante"),
    ]

    /// Desde el sur se ve al revés: crece del otro lado. Sin saber dónde está el teléfono, basta con su región.
    static func alReves(_ region: String?) -> Bool {
        guard let region else { return false }
        return ["AR", "AU", "BO", "BR", "BW", "CL", "LS", "MG", "MU", "MW", "MZ", "NA", "NZ", "PE", "PY", "SZ", "UY", "ZA", "ZM", "ZW"].contains(region)
    }
}
