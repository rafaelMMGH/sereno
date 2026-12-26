import SwiftUI

/// El trazo de un icono, dibujado en un cuadro de 24 por 24.
struct DibujoDeIcono: View {
    let icono: Icono
    /// El grosor del trazo dentro del cuadro de 24: más fino mientras más grande se dibuja.
    let grosor: CGFloat
    private let base: CGFloat
    @ScaledMetric private var escalado: CGFloat

    /// Crece con la letra, pero sin quitarle el lugar al nombre.
    private var lado: CGFloat { min(escalado, base * 1.35) }

    init(_ icono: Icono, _ lado: CGFloat, grosor: CGFloat = 1.6) {
        self.icono = icono
        self.grosor = grosor
        base = lado
        _escalado = ScaledMetric(wrappedValue: lado, relativeTo: .body)
    }

    var body: some View {
        Trazo(icono: icono)
            .stroke(style: StrokeStyle(lineWidth: lado * grosor / 24, lineCap: .round, lineJoin: .round))
            .frame(width: lado, height: lado)
            .accessibilityHidden(true)
    }

    private struct Trazo: Shape {
        let icono: Icono
        /// Son objetos, no flechas: se ven igual al leer de derecha a izquierda.
        var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

        func path(in r: CGRect) -> Path {
            icono.trazo.applying(CGAffineTransform(scaleX: r.width / 24, y: r.height / 24))
        }
    }
}

private extension Icono {
    var trazo: Path {
        var piezas = puntos.split(separator: " ")[...]
        func punto() -> CGPoint {
            let x = Double(piezas.removeFirst())!, y = Double(piezas.removeFirst())!
            return CGPoint(x: x, y: y)
        }
        return Path { p in
            while let orden = piezas.popFirst() {
                switch orden {
                case "M": p.move(to: punto())
                case "L": p.addLine(to: punto())
                case "C":
                    let uno = punto(), dos = punto()
                    p.addCurve(to: punto(), control1: uno, control2: dos)
                default: p.closeSubpath()
                }
            }
        }
    }

    /// Mover (M), línea (L), curva (C) y cerrar (Z), como en un SVG.
    var puntos: String {
        switch self {
        case .cama: "M 3 19 L 3 14 C 3 12.62 4.12 11.5 5.5 11.5 L 18.5 11.5 C 19.88 11.5 21 12.62 21 14 L 21 19 M 3 16.5 L 21 16.5 M 5 11.5 L 5 7.5 C 5 6.12 6.12 5 7.5 5 L 16.5 5 C 17.88 5 19 6.12 19 7.5 L 19 11.5 M 8.5 11.5 L 8.5 10 C 8.5 9.45 8.95 9 9.5 9 L 14.5 9 C 15.05 9 15.5 9.45 15.5 10 L 15.5 11.5"
        case .ducha: "M 5 21 L 5 7 C 5 5.07 6.57 3.5 8.5 3.5 C 10.43 3.5 12 5.07 12 7 L 12 8 M 7.5 12 C 7.5 9.51 9.51 7.5 12 7.5 C 14.49 7.5 16.5 9.51 16.5 12 Z M 9 15 L 9 16.5 M 12 15 L 12 16.5 M 15 15 L 15 16.5 M 9 19.5 L 9 21 M 12 19.5 L 12 21 M 15 19.5 L 15 21"
        case .tazon: "M 3 11.5 L 21 11.5 C 21 15.5 18.5 18 15.5 19 L 15.5 20.5 L 8.5 20.5 L 8.5 19 C 5.5 18 3 15.5 3 11.5 Z M 9.5 3.5 C 8.3 5 10.7 6 9.5 8 M 14.5 3.5 C 13.3 5 15.7 6 14.5 8"
        case .cepillo: "M 3 14 L 19.5 14 C 20.47 14 21.25 14.78 21.25 15.75 C 21.25 16.72 20.47 17.5 19.5 17.5 L 3 17.5 Z M 4.5 14 L 4.5 9.5 M 7 14 L 7 9.5 M 9.5 14 L 9.5 9.5 M 12 14 L 12 9.5"
        case .vaso: "M 5.5 3.5 L 18.5 3.5 L 17 20.5 L 7 20.5 Z M 6.2 11 C 8.2 9.5 10 12.5 12 11 C 14 9.5 15.8 12.5 17.8 11"
        case .pan: "M 7 5 L 17 5 C 18.59 5.05 19.94 6.17 20.29 7.72 C 20.64 9.27 19.91 10.86 18.5 11.6 L 18.5 19 C 18.5 19.55 18.05 20 17.5 20 L 6.5 20 C 5.95 20 5.5 19.55 5.5 19 L 5.5 11.6 C 4.09 10.86 3.36 9.27 3.71 7.72 C 4.06 6.17 5.41 5.05 7 5 Z M 9.5 9.5 L 14.5 14.5"
        case .cubiertos: "M 7 3 L 7 21 M 4.5 3 L 4.5 8 C 4.5 9.38 5.62 10.5 7 10.5 C 8.38 10.5 9.5 9.38 9.5 8 L 9.5 3 M 17 21 L 17 14 M 17 14 C 15 14 14 12 14 8.5 C 14 5 15.5 3 17 3 Z"
        case .caminar: "M 14.5 4 C 14.5 4.83 13.83 5.5 13 5.5 C 12.17 5.5 11.5 4.83 11.5 4 C 11.5 3.17 12.17 2.5 13 2.5 C 13.83 2.5 14.5 3.17 14.5 4 M 12.5 8 L 10.7 14 L 14 16.8 L 15 21 M 10.7 14 L 9.5 17.5 L 6.5 21 M 12.5 8 L 9 9.5 L 7.5 13 M 12.5 8 L 14.5 11.2 L 17.5 12.2"
        case .plato: "M 12 20.5 C 16.69 20.5 20.5 16.69 20.5 12 C 20.5 7.31 16.69 3.5 12 3.5 C 7.31 3.5 3.5 7.31 3.5 12 C 3.5 16.69 7.31 20.5 12 20.5 Z M 12 16.5 C 14.49 16.5 16.5 14.49 16.5 12 C 16.5 9.51 14.49 7.5 12 7.5 C 9.51 7.5 7.5 9.51 7.5 12 C 7.5 14.49 9.51 16.5 12 16.5 Z"
        case .estirar: "M 13.5 4.5 C 13.5 5.33 12.83 6 12 6 C 11.17 6 10.5 5.33 10.5 4.5 C 10.5 3.67 11.17 3 12 3 C 12.83 3 13.5 3.67 13.5 4.5 M 4.5 5 L 9.5 9.5 L 14.5 9.5 L 19.5 5 M 9.5 9.5 L 9.5 15 L 8 21 M 14.5 9.5 L 14.5 15 L 16 21 M 9.5 15 L 14.5 15"
        case .telefono: "M 6 3.5 L 9 3.5 L 10.5 8 L 8.5 9.5 C 9.7 12.16 11.84 14.3 14.5 15.5 L 16 13.5 L 20.5 15 L 20.5 18 C 20.5 18.57 20.26 19.11 19.85 19.49 C 19.43 19.87 18.86 20.06 18.3 20 C 10.91 18.9 5.1 13.09 4 5.7 C 3.94 5.14 4.13 4.57 4.51 4.15 C 4.89 3.74 5.43 3.5 6 3.5 Z"
        case .camisa: "M 8.5 4 L 3 7 L 5 11 L 7 10 L 7 20 L 17 20 L 17 10 L 19 11 L 21 7 L 15.5 4 C 15.5 5.93 13.93 7.5 12 7.5 C 10.07 7.5 8.5 5.93 8.5 4 Z"
        case .libro: "M 12 6.5 C 10 5 7 4.5 3.5 4.5 L 3.5 18 C 7 18 10 18.5 12 20 C 14 18.5 17 18 20.5 18 L 20.5 4.5 C 17 4.5 14 5 12 6.5 Z M 12 6.5 L 12 20"
        case .planta: "M 12 21 L 12 12 M 12 14.5 C 12 10.5 9.5 8 4.5 8 C 4.5 12.5 7 14.5 12 14.5 Z M 12 11 C 12 7 14.5 4.5 19.5 4.5 C 19.5 9 17 11 12 11 Z M 8 21 L 16 21"
        case .pesas: "M 6.5 7 L 6.5 17 M 3.5 9 L 3.5 15 M 17.5 7 L 17.5 17 M 20.5 9 L 20.5 15 M 6.5 12 L 17.5 12"
        case .pastilla: "M 5.5 12.5 L 12.5 5.5 C 14.16 3.84 16.84 3.84 18.5 5.5 C 20.16 7.16 20.16 9.84 18.5 11.5 L 11.5 18.5 C 9.84 20.16 7.16 20.16 5.5 18.5 C 3.84 16.84 3.84 14.16 5.5 12.5 Z M 9 9 L 15 15"
        case .luna: "M 20 14.5 C 17.03 15.34 13.85 14.51 11.67 12.33 C 9.49 10.15 8.66 6.97 9.5 4 C 5.56 5.12 2.98 8.88 3.36 12.96 C 3.74 17.03 6.97 20.26 11.04 20.64 C 15.12 21.02 18.88 18.44 20 14.5 Z"
        case .estrella: "M 12 4 L 14.5 9.2 L 20.2 10 L 16.1 14 L 17.1 19.7 L 12 17 L 6.9 19.7 L 7.9 14 L 3.8 10 L 9.5 9.2 Z"
        }
    }
}
