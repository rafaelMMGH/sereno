import SwiftUI

/// Un número que sube y baja de uno en uno.
struct Contador: View {
    let titulo: LocalizedStringKey
    let texto: String
    @Binding var valor: Int
    let limites: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 8) {
            boton("minus", -1)
            Text(texto)
                .texto(17, .semibold)
                .multilineTextAlignment(.center)
                .contentTransition(.numericText(value: Double(valor)))
                .frame(maxWidth: .infinity)
            boton("plus", 1)
        }
        .padding(6)
        .background(Tema.superficie, in: .capsule)
        .sensoryFeedback(.selection, trigger: valor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(titulo)
        .accessibilityValue(texto)
        .accessibilityAdjustableAction { cambiar($0 == .increment ? 1 : -1) }
    }

    private func boton(_ icono: String, _ paso: Int) -> some View {
        Button { cambiar(paso) } label: {
            Image(systemName: icono).font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44).control()
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(!limites.contains(valor + paso))
        .opacity(limites.contains(valor + paso) ? 1 : 0.35)
    }

    private func cambiar(_ paso: Int) {
        guard limites.contains(valor + paso) else { return }
        withAnimation(.smooth(duration: 0.25)) { valor += paso }
    }
}
