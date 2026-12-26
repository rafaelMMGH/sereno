import SwiftUI

/// Los colores de Hoy, además de los de `Tema`.
extension Tema {
    /// Por la tarde son blancas: el cielo de abajo es dorado.
    static func pastilla(_ momento: Momento) -> Color {
        momento == .tarde ? Color(claro: 0xFFFFFF, oscuro: 0x26325A) : Color(claro: 0xE8F1FD, oscuro: 0x26325A)
    }
    /// El círculo detrás de cada objeto. También es claro de noche: hay objetos muy oscuros.
    static func disco(_ momento: Momento) -> Color {
        momento == .tarde ? Color(claro: 0xEEF4FD, oscuro: 0xE3ECFB) : Color(claro: 0xFFFFFF, oscuro: 0xE3ECFB)
    }
    static func sombra(_ momento: Momento) -> Color {
        momento == .tarde ? Color(claro: 0x965A14, oscuro: 0x000000) : Color(claro: 0x3264BE, oscuro: 0x000000)
    }
    static let orbita = Color(claro: 0x468CF0, oscuro: 0x96C3FF)
    /// El gris del texto, más azul que el de las otras pantallas para ir con el cielo.
    static let gris = Color(claro: 0x5B667A, oscuro: 0xA6B1CB)
}

/// El fondo de Hoy: el cielo de cada momento. Al cambiar, un cielo se vuelve el otro.
struct Cielo: View {
    let paisaje: Paisaje

    /// Lo que tarda en pasar de un momento a otro.
    static let cambio = Animation.smooth(duration: 0.6)

    var body: some View {
        ZStack {
            Degradado(colores: Degradado.colores(paisaje))
            if paisaje.momento == .noche { Estrellas().transition(.opacity) }
        }
        .animation(Self.cambio, value: paisaje)
        .accessibilityHidden(true)
    }
}

private struct Degradado: View, Animatable {
    /// Rojo, verde y azul de cada parada.
    var colores: Numeros

    /// Las paradas de los tres momentos juntas, para que un cielo pueda volverse otro.
    private static let paradas = Set(Momento.allCases.flatMap { Paisaje(momento: $0).paradas }).sorted()

    static func colores(_ paisaje: Paisaje) -> Numeros {
        let cielo = paisaje.cielo.map { hex in [16, 8, 0].map { Double(hex >> UInt32($0) & 0xFF) / 255 } }
        let suyas = paisaje.paradas
        return Numeros(lista: paradas.flatMap { lugar in
            let i = min(suyas.lastIndex { $0 <= lugar }!, suyas.count - 2)
            let avance = (lugar - suyas[i]) / (suyas[i + 1] - suyas[i])
            return zip(cielo[i], cielo[i + 1]).map { $0 + ($1 - $0) * avance }
        })
    }

    nonisolated var animatableData: Numeros {
        get { colores }
        set { colores = newValue }
    }

    var body: some View {
        LinearGradient(
            stops: Self.paradas.enumerated().map { i, lugar in
                let c = colores.lista[(i * 3)..<(i * 3 + 3)].map { min(max($0, 0), 1) }
                return .init(color: Color(red: c[0], green: c[1], blue: c[2]), location: lugar)
            },
            startPoint: .top, endPoint: .bottom
        )
    }
}

private struct Estrellas: View {
    /// Siempre las mismas: dónde van (de 0 a 1), qué tan grandes y qué tanto se ven.
    private static let todas: [(lugar: CGPoint, radio: CGFloat, luz: CGFloat)] = {
        var semilla: UInt32 = 7
        func azar() -> CGFloat {
            semilla = semilla &* 1_664_525 &+ 1_013_904_223
            return CGFloat(semilla >> 8) / CGFloat(1 << 24)
        }
        return (0..<46).map { _ in
            let y = azar() * 0.66
            return (CGPoint(x: azar(), y: y), 0.7 + 0.6 * azar() * azar(), (0.25 + 0.6 * azar()) * (1 - y * 1.1))
        }
    }()

    var body: some View {
        Canvas { lienzo, tamano in
            for estrella in Self.todas {
                let c = CGPoint(x: estrella.lugar.x * tamano.width, y: estrella.lugar.y * tamano.height), r = estrella.radio
                lienzo.fill(
                    Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                    with: .color(Color(hex: 0xDCE6FF).opacity(estrella.luz))
                )
            }
        }
    }
}

/// Un objeto en 3D sobre su círculo.
struct ObjetoEnDisco: View {
    let objeto: String
    var disco: CGFloat = 40
    var lado: CGFloat = 36
    var fondo = Tema.disco(.manana)

    var body: some View {
        Image(objeto)
            .resizable()
            .interpolation(.high)
            .frame(width: lado, height: lado)
            .frame(width: disco, height: disco)
            .background(fondo, in: .circle)
            .accessibilityHidden(true)
    }
}

extension Actividad {
    /// Su dibujo en 3D. De noche, los cubiertos son la cena.
    var objeto: String {
        icono == .cubiertos && iconoElegido == nil && momento == .noche ? "objeto-cena" : icono.objeto
    }
}

extension Icono {
    var objeto: String { "objeto-\(rawValue)" }
}

/// Mañana, Tarde y Noche.
struct SelectorDeMomento: View {
    @Binding var momento: Momento
    /// «2 de 6», para quien no ve la pantalla.
    let avance: (Momento) -> String
    let icono: (Momento) -> String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            pastillas(disco: 36, espacio: 8)
            pastillas(disco: 30, espacio: 5)
            pastillas(disco: nil, espacio: 5)
        }
        .frame(maxWidth: .infinity)
        // Los tres tienen que caber en un renglón.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func pastillas(disco: CGFloat?, espacio: CGFloat) -> some View {
        HStack(spacing: espacio) {
            ForEach(Momento.allCases) { m in
                let elegido = m == momento
                Button { withAnimation(.smooth(duration: 0.25)) { momento = m } } label: {
                    HStack(spacing: 7) {
                        if let disco {
                            Image(icono(m))
                                .resizable()
                                .interpolation(.high)
                                .frame(width: disco - 7, height: disco - 7)
                                .frame(width: disco, height: disco)
                                .background(m == .noche ? Color(hex: 0x141D42) : elegido ? Color(hex: 0xE3ECFB) : .white.opacity(0.34), in: .circle)
                        }
                        Text(m.nombre)
                            .texto(16, elegido ? .semibold : .medium)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .foregroundStyle(elegido ? Color(hex: 0x15203A) : Tema.tinta)
                    .padding(.leading, disco == nil ? 14 : 6)
                    .padding(.trailing, disco == nil ? 14 : espacio == 8 ? 14 : 10)
                    .frame(minHeight: 48)
                    .modifier(PastillaDeMomento(elegido: elegido))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(m.nombre)
                .accessibilityValue(avance(m))
                .accessibilityAddTraits(elegido ? .isSelected : [])
            }
        }
    }
}

private struct PastillaDeMomento: ViewModifier {
    let elegido: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(elegido ? .regular.tint(.white).interactive() : .regular.interactive(), in: .capsule)
        } else {
            content
                .background(elegido ? AnyShapeStyle(.white) : AnyShapeStyle(.thinMaterial), in: .capsule)
                .contentShape(.capsule)
        }
    }
}
