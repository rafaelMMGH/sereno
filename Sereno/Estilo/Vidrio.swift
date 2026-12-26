import SwiftUI

// Liquid Glass es de iOS 26. Va solo en los controles y la navegación, como pide Apple: el contenido
// (las filas, las fichas, las cuadrículas) se queda opaco. Antes de iOS 26, los mismos controles van sólidos.

/// Un botón ancho de vidrio.
struct BotonDeVidrio: View {
    enum Relieve {
        /// La acción más importante de la pantalla. Solo una.
        case principal(Color = Tema.tinta, texto: Color = Tema.fondo)
        case secundario(texto: Color = Tema.tinta)
    }

    let titulo: LocalizedStringKey
    let relieve: Relieve
    let icono: String?
    let accion: () -> Void

    @Environment(\.isEnabled) private var activo

    init(_ titulo: LocalizedStringKey, _ relieve: Relieve = .principal(), icono: String? = nil, accion: @escaping () -> Void) {
        self.titulo = titulo
        self.relieve = relieve
        self.icono = icono
        self.accion = accion
    }

    var body: some View {
        if #available(iOS 26, *) {
            switch relieve {
            case .principal(let color, let texto):
                Button(action: accion) { etiqueta(activo ? texto : Tema.secundario, alto: 40) }
                    .buttonStyle(.glassProminent)
                    .tint(activo ? color : Tema.vacio)
            case .secundario(let texto):
                Button(action: accion) { etiqueta(activo ? texto : Tema.apagado, alto: 40) }
                    .buttonStyle(.glass)
            }
        } else {
            switch relieve {
            case .principal(let color, let texto):
                Button(action: accion) {
                    etiqueta(texto, alto: 54)
                        .background(color.opacity(activo ? 1 : 0.35), in: .capsule)
                }
                .buttonStyle(.plain)
            case .secundario(let texto):
                Button(action: accion) {
                    etiqueta(activo ? texto : Tema.apagado, alto: 54)
                        .overlay { Capsule().strokeBorder(Tema.apagado, lineWidth: 1.5) }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func etiqueta(_ color: Color, alto: CGFloat) -> some View {
        HStack(spacing: 10) {
            if let icono { Image(systemName: icono).font(.system(size: 17, weight: .medium)) }
            Text(titulo).multilineTextAlignment(.center)
        }
            .texto(16, .semibold)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: alto)
    }
}

/// Elegir una de pocas opciones. Es el control del sistema: al mantener presionado, el vidrio sigue al dedo.
struct Selector<Valor: Hashable>: View {
    let titulo: LocalizedStringKey
    @Binding var valor: Valor
    let opciones: [(valor: Valor, nombre: String)]

    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        // El control del sistema no crece con la letra muy grande.
        if letra.isAccessibilitySize {
            VStack(spacing: 8) {
                ForEach(opciones, id: \.valor) { opcion in
                    Opcion(titulo: opcion.nombre, elegida: opcion.valor == valor, peso: .semibold, alto: 48, ancha: true) {
                        valor = opcion.valor
                    }
                }
            }
        } else {
            Picker(titulo, selection: $valor) {
                ForEach(opciones, id: \.valor) { Text($0.nombre).tag($0.valor) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
            .labelsHidden()
        }
    }
}

extension View {
    /// Lo que flota al pie. El contenido pasa por debajo y el sistema lo difumina para que se lea.
    @ViewBuilder
    func alPie(@ViewBuilder _ contenido: () -> some View) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom, spacing: 0) {
                contenido().padding(.horizontal, Tema.margen).padding(.vertical, 8)
            }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                contenido().padding(.horizontal, Tema.margen).padding(.vertical, 8).background(Tema.fondo)
            }
        }
    }

    /// Para un pie con letras sin fondo: difuminar no alcanza, así que lo de abajo se desvanece en la página.
    func sobreLaPagina() -> some View {
        background {
            VStack(spacing: 0) {
                LinearGradient(colors: [Tema.fondo.opacity(0), Tema.fondo], startPoint: .top, endPoint: .bottom)
                    .frame(height: 20)
                Tema.fondo
            }
            .padding(.top, -20)
            .padding(.horizontal, -Tema.margen)
            // Hasta la orilla de la pantalla: el pie no la toca, así que ignorar el área segura no lo estira.
            .padding(.bottom, -80)
        }
    }

    /// El botón del que nace una hoja.
    @ViewBuilder
    func origen(_ id: some Hashable, en espacio: Namespace.ID) -> some View {
        if #available(iOS 26, *) {
            matchedTransitionSource(id: id, in: espacio)
        } else {
            self
        }
    }

    /// Una hoja que nace del botón que la abrió y vuelve a él.
    @ViewBuilder
    func nace(de origen: some Hashable, en espacio: Namespace.ID) -> some View {
        if #available(iOS 26, *) {
            navigationTransition(.zoom(sourceID: origen, in: espacio))
        } else {
            self
        }
    }
}

extension ToolbarContent {
    @ToolbarContentBuilder
    func origen(_ id: some Hashable, en espacio: Namespace.ID) -> some ToolbarContent {
        if #available(iOS 26, *) {
            matchedTransitionSource(id: id, in: espacio)
        } else {
            self
        }
    }
}

/// Separa dos botones de la barra en dos piezas de vidrio.
struct SeparadorDeBarra: ToolbarContent {
    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
    }
}

/// Cierra una hoja sin guardar: la equis del sistema.
struct BotonDeCerrar: View {
    let accion: () -> Void

    var body: some View {
        if #available(iOS 26, *) {
            Button(role: .close, action: accion)
        } else {
            Button("Cancelar", action: accion)
        }
    }
}
