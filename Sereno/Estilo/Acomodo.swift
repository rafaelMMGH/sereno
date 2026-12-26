import CoreGraphics
import Foundation

/// Dónde va cada cosa en Hoy: la esfera y las páginas de pastillas pendientes.
/// La esfera y la zona de las pendientes dependen solo de la pantalla y de la letra: haya lo que haya, no se mueven.
struct Acomodo: Equatable {
    /// Lo que hay para acomodar.
    struct Medidas: Equatable {
        /// El lugar que deja la pantalla entre sus barras.
        var tamano: CGSize
        /// Hasta dónde llegan Mañana, Tarde y Noche.
        var techo: CGFloat
        /// Lo que ocupa un botón abajo. Se aparta siempre, aunque el momento no lleve botón.
        var pie: CGFloat = 0
        var pastilla: CGFloat = 48
        /// Se lee de derecha a izquierda.
        var alReves = false
    }

    static let espacio: CGFloat = 8
    static let margen: CGFloat = 12
    /// Lo que separa los botones de las pestañas y del «+».
    static let sobreLaBarra: CGFloat = 20
    static let filas = 2, porFila = 3
    /// Lo que va de las pastillas a los botones. Ahí caben los puntos que dicen en qué página se está.
    static let puntos: CGFloat = 26
    /// Lo que sube o baja la órbita desde el centro, con todo y lo que gira en ella.
    private static let mediaOrbita: CGFloat = 90
    private static let escalaMinima: CGFloat = 0.6, escalaMaxima: CGFloat = 1.3

    /// El centro de cada pastilla pendiente. La segunda página sigue a la derecha de la primera.
    private(set) var lugares: [UUID: CGPoint] = [:]
    private(set) var pagina: [UUID: Int] = [:]
    private(set) var paginas = 1
    private(set) var centro: CGPoint = .zero
    /// 1 es el tamaño del diseño.
    private(set) var escala: CGFloat = 1
    /// De dónde a dónde llegan las pastillas, sin contar los puntos.
    private(set) var zona: ClosedRange<CGFloat> = 0...0
    /// La esfera crece un poco en los iPhone más anchos.
    private(set) var base: CGFloat = 1
    private(set) var tamano: CGSize = .zero
    private(set) var alReves = false

    /// Hasta aquí el nombre va en una sola línea. Con esto caben dos en una fila.
    static func pastillaMedia(_ ancho: CGFloat) -> CGFloat { (ancho - margen * 2 - espacio) / 2 }

    init(_ pendientes: [(id: UUID, ancho: CGFloat)], en m: Medidas) {
        tamano = m.tamano
        alReves = m.alReves
        let ancho = m.tamano.width
        base = min(max(ancho / 390, 0.9), 1.15)
        let media = Self.mediaOrbita * base
        let paso = m.pastilla + Self.espacio

        // Dos filas, o una si la letra es tan grande que ya no dejarían ver la esfera.
        let piso = m.tamano.height - Self.sobreLaBarra - m.pie - Self.puntos
        let paraFilas = piso - m.techo - media * 2 * Self.escalaMinima - 10
        let porPagina = min(max(Int((paraFilas + Self.espacio) / paso), 1), Self.filas)
        let inicio = piso - CGFloat(porPagina) * paso + Self.espacio
        zona = inicio...max(piso, inicio)

        let libre = inicio - m.techo
        escala = min(max((libre - 16) / (media * 2), Self.escalaMinima), Self.escalaMaxima)
        // Un poco arriba del medio, porque debajo va su reflejo.
        centro = CGPoint(x: ancho / 2, y: m.techo + max(libre * 0.48, min(media * escala, libre / 2)))

        let renglones = Self.renglones(pendientes, ancho: ancho - Self.margen * 2)
        paginas = max(1, (renglones.count + porPagina - 1) / porPagina)
        for (i, renglon) in renglones.enumerated() {
            let (hoja, fila) = i.quotientAndRemainder(dividingBy: porPagina)
            let total = renglon.reduce(0) { $0 + $1.ancho } + Self.espacio * CGFloat(renglon.count - 1)
            var x = (ancho - total) / 2 + CGFloat(hoja) * ancho
            for pastilla in renglon {
                let medio = x + pastilla.ancho / 2
                lugares[pastilla.id] = CGPoint(
                    x: m.alReves ? ancho - medio : medio,
                    y: inicio + CGFloat(fila) * paso + m.pastilla / 2
                )
                pagina[pastilla.id] = hoja
                x += pastilla.ancho + Self.espacio
            }
        }
    }

    /// De una a tres por fila, según lo largo de sus nombres: cada pastilla va en la primera donde quepa,
    /// y ninguna se queda sola si otra fila le puede dar compañía.
    static func renglones(_ pastillas: [(id: UUID, ancho: CGFloat)], ancho: CGFloat) -> [[(id: UUID, ancho: CGFloat)]] {
        var renglones: [[(id: UUID, ancho: CGFloat)]] = []
        func ocupado(_ i: Int) -> CGFloat { renglones[i].reduce(-espacio) { $0 + $1.ancho + espacio } }
        for pastilla in pastillas {
            if let i = renglones.indices.first(where: { renglones[$0].count < porFila && ocupado($0) + espacio + pastilla.ancho <= ancho }) {
                renglones[i].append(pastilla)
            } else {
                renglones.append([pastilla])
            }
        }
        for i in renglones.indices where renglones[i].count == 1 {
            let otra = renglones.indices.last { $0 != i && renglones[$0].count == porFila && ocupado(i) + espacio + renglones[$0].last!.ancho <= ancho }
            if let otra { renglones[i].insert(renglones[otra].removeLast(), at: 0) }
        }
        return renglones
    }
}
