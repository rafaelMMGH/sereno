import SwiftUI

/// Los tamaños del diseño, que crecen con el tamaño de texto elegido en el iPhone.
private struct Texto: ViewModifier {
    @ScaledMetric private var tamano: CGFloat
    private let peso: Font.Weight
    private let base: CGFloat

    init(_ tamano: CGFloat, _ peso: Font.Weight, _ estilo: Font.TextStyle) {
        _tamano = ScaledMetric(wrappedValue: tamano, relativeTo: estilo)
        self.peso = peso
        base = tamano
    }

    func body(content: Content) -> some View {
        content
            .font(.system(size: tamano, weight: peso))
            .tracking(base >= 28 ? -0.02 * tamano : 0)
    }
}

extension View {
    func texto(_ tamano: CGFloat, _ peso: Font.Weight = .regular) -> some View {
        modifier(Texto(tamano, peso, tamano >= 28 ? .largeTitle : .body))
    }
}
