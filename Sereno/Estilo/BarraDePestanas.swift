import SwiftUI

/// Las medidas de la barra de pestañas de iOS 26.
enum AlturaDePestanas {
    static let barra: CGFloat = 62
    /// Lo que la separa del borde de la pantalla. La barra del sistema lo trae por dentro, también a los lados.
    static let borde: CGFloat = 21
    static let ancho: CGFloat = 189
}

/// Las pestañas a la izquierda. `TabView` siempre las centra, así que aquí va suelta la misma barra
/// del sistema: al mantener presionado, el vidrio sigue al dedo.
@available(iOS 26, *)
struct BarraDePestanas: UIViewRepresentable {
    @Binding var pestana: Pestana
    let alRepetir: () -> Void

    func makeCoordinator() -> Coordinador { Coordinador(self) }

    func makeUIView(context: Context) -> UITabBar {
        let barra = UITabBar()
        barra.items = Pestana.allCases.map {
            UITabBarItem(title: $0.nombre, image: UIImage(systemName: $0.icono), tag: $0.rawValue)
        }
        barra.tintColor = UIColor(Tema.enlace)
        // Si se atenúa con un panel abierto, no se entera de que el tema cambió.
        barra.tintAdjustmentMode = .normal
        barra.delegate = context.coordinator
        return barra
    }

    func updateUIView(_ barra: UITabBar, context: Context) {
        context.coordinator.vista = self
        let elegida = barra.items?.first { $0.tag == pestana.rawValue }
        if barra.selectedItem !== elegida { barra.selectedItem = elegida }
    }

    func sizeThatFits(_ propuesta: ProposedViewSize, uiView: UITabBar, context: Context) -> CGSize? {
        CGSize(
            width: AlturaDePestanas.ancho + AlturaDePestanas.borde * 2,
            height: AlturaDePestanas.barra + AlturaDePestanas.borde
        )
    }

    final class Coordinador: NSObject, UITabBarDelegate {
        var vista: BarraDePestanas

        init(_ vista: BarraDePestanas) { self.vista = vista }

        func tabBar(_ barra: UITabBar, didSelect item: UITabBarItem) {
            guard let nueva = Pestana(rawValue: item.tag) else { return }
            if nueva == vista.pestana { vista.alRepetir() } else { vista.pestana = nueva }
        }
    }
}

extension View {
    /// Deja libre abajo el lugar de las pestañas.
    @ViewBuilder
    func sobreLasPestanas() -> some View {
        if #available(iOS 26, *) {
            modifier(SobreLasPestanas())
        } else {
            self
        }
    }
}

@available(iOS 26, *)
private struct SobreLasPestanas: ViewModifier {
    func body(content: Content) -> some View {
        content
            .safeAreaBar(edge: .bottom, spacing: 0) {
                // Lo que la barra sube por encima del margen seguro del iPhone (34 puntos).
                Color.clear.frame(height: AlturaDePestanas.barra + AlturaDePestanas.borde - 34)
            }
            .toolbarVisibility(.hidden, for: .tabBar)
    }
}
