import SwiftUI

/// Los colores de Ritmo, además de los de `Tema`.
extension Tema {
    /// Detrás del título.
    static let cabecera = Color(claro: 0xE4EDFB, oscuro: 0x0D1120)
    static let carta = Color(claro: 0xF2F6FD, oscuro: 0x1E2540)
    /// Lo que va encima de una carta: controles y notas.
    static let sobreCarta = Color(claro: 0xFFFFFF, oscuro: 0x2F3859)
    static let division = Color(claro: 0xCBD7EA, oscuro: 0x3A4366)
    /// El lugar de una columna, con sus rayas.
    static let pista = Color(claro: 0xFFFFFF, oscuro: 0x232B49)
    static let rayas = Color(claro: 0xE1E9F6, oscuro: 0x303A5E)
    static let bordeDePista = Color(claro: 0xDCE5F4, oscuro: 0x333D62)
    static let columnaAbajo = Color(claro: 0xB4CEFF, oscuro: 0x24408F)
    static let anillo = Color(claro: 0xD3E1FB, oscuro: 0x2E3A66)
}

extension View {
    /// Una sección de Ritmo.
    func carta(radio: CGFloat) -> some View {
        background(Tema.carta, in: .rect(cornerRadius: radio))
    }

    /// Un control encima de una carta: de vidrio desde iOS 26.
    @ViewBuilder
    func control(elegido: Bool = false) -> some View {
        let color = foregroundStyle(elegido ? Tema.fondo : Tema.tinta).contentShape(.capsule)
        if #available(iOS 26, *) {
            color.glassEffect(elegido ? .regular.tint(Tema.tinta).interactive() : .regular.interactive(), in: .capsule)
        } else {
            color.background(elegido ? Tema.tinta : Tema.sobreCarta, in: .capsule)
        }
    }
}

/// Una nota corta en una cápsula: «Más constante».
struct Nota: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Text(texto)
            .texto(13, .semibold)
            .foregroundStyle(Tema.enlace)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Tema.sobreCarta, in: .capsule)
    }
}

/// Qué parte se hizo, como un anillo.
struct Anillo: View {
    let parte: Double
    let grueso: CGFloat

    @Environment(\.accessibilityReduceMotion) private var menosMovimiento

    var body: some View {
        ZStack {
            Circle().stroke(Tema.anillo, lineWidth: grueso)
            // Se gira la figura y no la vista: así empieza arriba también de derecha a izquierda.
            Circle()
                .rotation(.degrees(-90))
                .trim(from: 0, to: parte)
                .stroke(Tema.hecho, style: StrokeStyle(lineWidth: grueso, lineCap: .round))
                // Con el cero, la punta redonda dejaría un punto.
                .opacity(parte > 0 ? 1 : 0)
        }
        .padding(grueso / 2)
        .animation(menosMovimiento ? nil : .smooth(duration: 0.45), value: parte)
        .accessibilityHidden(true)
    }
}

/// Rayas en diagonal: el lugar de lo que aún no se llena.
struct Rayas: View {
    var grueso: CGFloat = 3
    var paso: CGFloat = 12.7

    var body: some View {
        Canvas { lienzo, tamano in
            var trazo = Path()
            for x in stride(from: -tamano.height, to: tamano.width, by: paso) {
                trazo.move(to: CGPoint(x: x, y: tamano.height))
                trazo.addLine(to: CGPoint(x: x + tamano.height, y: 0))
            }
            lienzo.stroke(trazo, with: .color(Tema.rayas), lineWidth: grueso)
        }
        .background(Tema.pista)
        .accessibilityHidden(true)
    }
}

/// Todas del mismo ancho. Si a una no le alcanza, cada una toma lo suyo y el espacio que sobra se reparte.
struct Parejas: Layout {
    var espacio: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideales = subviews.map { $0.sizeThatFits(.unspecified) }
        let ancho = proposal.width ?? ideales.reduce(0) { $0 + $1.width } + huecos(subviews)
        return CGSize(width: ancho, height: ideales.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let ideales = subviews.map { $0.sizeThatFits(.unspecified).width }
        let libre = bounds.width - huecos(subviews), igual = libre / CGFloat(subviews.count)
        let sobra = (libre - ideales.reduce(0, +)) / CGFloat(subviews.count)
        var x = bounds.minX
        for (vista, ideal) in zip(subviews, ideales) {
            // Si ni así caben, cada texto se encoge en su parte.
            let ancho = ideales.max()! <= igual || sobra < 0 ? igual : ideal + sobra
            vista.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: ancho, height: bounds.height))
            x += ancho + espacio
        }
    }

    private func huecos(_ subviews: Subviews) -> CGFloat { espacio * CGFloat(max(subviews.count - 1, 0)) }
}
