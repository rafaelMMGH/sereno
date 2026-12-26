import SwiftUI

/// El check del diseño.
struct Check: View {
    @ScaledMetric private var lado: CGFloat

    init(_ lado: CGFloat = 18) {
        _lado = ScaledMetric(wrappedValue: lado, relativeTo: .body)
    }

    var body: some View {
        Trazo()
            .stroke(style: StrokeStyle(lineWidth: lado * 2.4 / 18, lineCap: .round, lineJoin: .round))
            .frame(width: lado, height: lado)
            .accessibilityHidden(true)
    }

    private struct Trazo: Shape {
        /// Un check es igual en todos los idiomas: no se voltea al leer de derecha a izquierda.
        var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

        func path(in r: CGRect) -> Path {
            let u = r.width / 18
            return Path { p in
                p.move(to: CGPoint(x: 3.5 * u, y: 9.5 * u))
                p.addLine(to: CGPoint(x: 7.1 * u, y: 13.1 * u))
                p.addLine(to: CGPoint(x: 14.5 * u, y: 5.1 * u))
            }
        }
    }
}

/// Una acción secundaria, sin relleno.
struct BotonDeTexto: View {
    let titulo: LocalizedStringKey
    let color: Color
    let accion: () -> Void

    init(_ titulo: LocalizedStringKey, color: Color, accion: @escaping () -> Void) {
        self.titulo = titulo
        self.color = color
        self.accion = accion
    }

    var body: some View {
        Button(action: accion) {
            Text(titulo)
                .texto(16, .semibold)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Una hoja desde abajo, del alto de su contenido.
struct Hoja<Contenido: View>: View {
    @ViewBuilder let contenido: Contenido
    @State private var alto: CGFloat = 400
    @Environment(\.sobreLaNoche) private var sobreLaNoche

    var body: some View {
        ScrollView {
            contenido
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 8)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { alto = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(alto)])
        .modifier(FondoDeHoja())
        .preferredColorScheme(sobreLaNoche ? .dark : nil)
    }
}

extension EnvironmentValues {
    /// Detrás está el cielo de la noche, que es oscuro con cualquier tema: el vidrio de encima también tiene que serlo.
    @Entry var sobreLaNoche = false
}

/// Desde iOS 26 la hoja ya es de vidrio; antes hay que darle fondo.
private struct FondoDeHoja: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
        } else {
            content.presentationCornerRadius(34).presentationBackground(Tema.superficie)
        }
    }
}

/// Una opción que se elige: rellena de tinta cuando está elegida.
struct Opcion: View {
    let titulo: String
    var icono: Icono?
    var elegida: Bool
    var tamano: CGFloat = 15
    var peso: Font.Weight = .medium
    var alto: CGFloat = 44
    var ancha = false
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 8) {
                if let icono { DibujoDeIcono(icono, 22) }
                Text(titulo)
                    .texto(tamano, peso)
                    .multilineTextAlignment(.center)
            }
            .padding(.leading, ancha ? 4 : icono == nil ? 16 : 12)
            .padding(.trailing, ancha ? 4 : 16)
            .frame(maxWidth: ancha ? .infinity : nil, minHeight: alto)
            .foregroundStyle(elegida ? Tema.fondo : Tema.tinta)
            .background(elegida ? Tema.tinta : Tema.superficie, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(elegida ? .isSelected : [])
    }
}

/// Coloca las vistas en renglones, como palabras.
struct Renglones: Layout {
    var espacio: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let marcos = marcos(ancho: proposal.width ?? .infinity, subviews)
        return CGSize(
            width: marcos.map(\.maxX).max() ?? 0,
            height: marcos.map(\.maxY).max() ?? 0
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (vista, marco) in zip(subviews, marcos(ancho: bounds.width, subviews)) {
            vista.place(
                at: CGPoint(x: bounds.minX + marco.minX, y: bounds.minY + marco.minY),
                proposal: ProposedViewSize(marco.size)
            )
        }
    }

    private func marcos(ancho: CGFloat, _ subviews: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, altoDelRenglon: CGFloat = 0
        return subviews.map { vista in
            let tamano = vista.sizeThatFits(ProposedViewSize(width: ancho, height: nil))
            if x > 0, x + tamano.width > ancho {
                x = 0
                y += altoDelRenglon + espacio
                altoDelRenglon = 0
            }
            defer {
                x += tamano.width + espacio
                altoDelRenglon = max(altoDelRenglon, tamano.height)
            }
            return CGRect(origin: CGPoint(x: x, y: y), size: tamano)
        }
    }
}

/// Los últimos siete días: alta si se hizo, mediana si quedó a medias, punto si no, punto tenue si no tocaba.
struct Barritas: View {
    let semana: [Huella]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(semana.enumerated()), id: \.offset) { _, huella in
                Capsule()
                    .frame(width: 4, height: huella == .hecha ? 20 : huella == .aMedias ? 12 : 6)
                    .opacity(huella == .hecha ? 1 : huella == .descanso ? 0.2 : huella == .aMedias ? 0.7 : 0.5)
            }
        }
        .frame(height: 20)
    }
}

/// Un día en la cuadrícula de un hábito.
struct CuadroDeDia: View {
    let cuadro: Cuadro
    var hecho = Tema.hecho
    var vacio = Tema.vacio
    var tinta = Tema.tinta
    var radio: CGFloat = 7

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: radio)
        switch cuadro {
        case .hecho: forma.fill(hecho)
        case .aMedias: forma.fill(hecho.opacity(0.45))
        case .sinHacer: forma.fill(vacio)
        case .descanso: forma.fill(vacio.opacity(0.4))
        case .hoy: forma.strokeBorder(tinta, lineWidth: 2)
        case .fuera: forma.strokeBorder(vacio, lineWidth: 1.5)
        }
    }
}
