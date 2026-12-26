import SwiftUI

// El sol o la luna de Hoy y lo que lo rodea. En cada cuadro, `Orbita` dice dónde va.

struct Esfera: View {
    let escena: Orbita.Escena
    let paisaje: Paisaje

    var body: some View {
        let late = sin(escena.pulso * .pi) * 0.07
        Burbuja(paisaje: paisaje, tiempo: escena.tiempo, luz: escena.luz, pulso: escena.pulso)
            .animation(Cielo.cambio, value: paisaje)
            .scaleEffect(escena.escala * (1 + late))
            .frame(width: Burbuja.diametro * escena.escala, height: Burbuja.diametro * escena.escala)
            .contentShape(.circle)
    }
}

/// El halo, los rayos, la mitad de atrás de las órbitas, la onda al llegar y la cola de la que vuela.
struct DetrasDeLaEsfera: View {
    let escena: Orbita.Escena
    let paisaje: Paisaje

    var body: some View {
        let e = escena
        let brilla = 0.86 + 0.2 * e.luz + sin(e.pulso * .pi) * 0.14
        ZStack {
            ZStack {
                Resplandor(paisaje: paisaje, giro: e.tiempo * 1.2)
                    .scaleEffect(e.escala * brilla)
                    .position(x: e.centro.x, y: e.centro.y + e.flota)
                    .id(paisaje)
                    .transition(.opacity)
            }
            .animation(Cielo.cambio, value: paisaje)
            Canvas { lienzo, _ in
                let centro = CGPoint(x: e.centro.x, y: e.centro.y + e.flota)
                if e.pulso > 0 {
                    let onda = 80 * e.escala * (1 + (1 - e.pulso) * 0.9)
                    lienzo.stroke(
                        Path(ellipseIn: CGRect(x: centro.x - onda, y: centro.y - onda, width: onda * 2, height: onda * 2)),
                        with: .color(paisaje.orbita.opacity(e.pulso)), lineWidth: 2
                    )
                }
                if !e.cola.isEmpty {
                    lienzo.drawLayer { capa in
                        capa.addFilter(.blur(radius: 4))
                        for rastro in e.cola {
                            let p = rastro.lugar, r = 4 + 14 * rastro.fuerza
                            capa.fill(
                                Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                                with: .color(Tema.orbita.opacity(0.09 * rastro.fuerza))
                            )
                        }
                    }
                }
            }
            Anillos(escena: e, color: paisaje.orbita, delante: false)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

private struct Resplandor: View {
    let paisaje: Paisaje
    /// En grados.
    let giro: CGFloat

    private static let radio: CGFloat = 146

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(gradient: paisaje.halo, center: .center, startRadius: 0, endRadius: Self.radio))
            if paisaje.momento == .tarde, !paisaje.cubierto {
                Image("rayos")
                    .resizable()
                    .rotationEffect(.degrees(giro))
                    .opacity(paisaje.oscuro ? 0.43 : 0.62)
            }
        }
        .frame(width: Self.radio * 2, height: Self.radio * 2)
    }
}

/// Media órbita: la de atrás va bajo la esfera y la de adelante encima.
struct Anillos: View {
    let escena: Orbita.Escena
    let color: Color
    let delante: Bool

    var body: some View {
        ZStack {
            media(-1)
            if escena.segunda > 0.01 { media(1).opacity(escena.segunda) }
        }
    }

    private func media(_ lado: CGFloat) -> some View {
        Path { p in
            for i in 0...48 {
                let a = (delante ? 0 : CGFloat.pi) + CGFloat(i) / 48 * .pi
                let punto = CGPoint(x: escena.radios.width * cos(a), y: escena.radios.height * sin(a))
                if i == 0 { p.move(to: punto) } else { p.addLine(to: punto) }
            }
        }
        .applying(CGAffineTransform(translationX: escena.centro.x, y: escena.centro.y).rotated(by: lado * Orbita.inclinacion))
        .stroke(color.opacity(delante ? 1 : 0.6), lineWidth: delante ? 1.3 : 1)
    }
}

// MARK: - Las nubes

/// Lo que pasa delante del sol: las nubes del amanecer y, si se sabe, las del clima, la lluvia, la nieve o la niebla.
/// Las medidas son las del diseño, desde el centro del sol. De noche no hay nada.
struct DelanteDelSol: View {
    let escena: Orbita.Escena
    let paisaje: Paisaje

    /// Quietas cuando la órbita también lo está.
    private var t: CGFloat { escena.tiempo }

    var body: some View {
        ZStack {
            ZStack { contenido }
                .scaleEffect(escena.escala / 1.3)
                .position(x: escena.centro.x, y: escena.centro.y + escena.flota * 0.5)
                .id(paisaje)
                .transition(.opacity)
        }
        .animation(Cielo.cambio, value: paisaje)
    }

    @ViewBuilder
    private var contenido: some View {
        switch (paisaje.momento, paisaje.clima) {
        case (.noche, _), (.tarde, .despejado):
            EmptyView()
        case (.manana, .despejado):
            nube("nube-dos", 116, -112, 43, vaiven: 5).opacity(0.92)
            nube("nube", 108, 118, 54, vaiven: -5).opacity(0.92)
            Image("banco").resizable().scaledToFit().frame(width: 304).offset(x: sin(t * 0.22) * 3, y: 84)
        case (_, .parcial):
            nube("nube-dos", 96, -92, -48, vaiven: 7)
            nube("nube", 190, 46, 71, vaiven: -6)
        case (_, .nublado):
            nube("nube-gris", 176, 72, -25, vaiven: 8)
            nube("nube", 236, -18, 65, vaiven: -5)
        case (_, .niebla):
            bruma(190, 20, -25, -36, 14)
            bruma(232, 26, 76, 3, -12)
            bruma(214, 24, -43, 40, 16)
            bruma(236, 28, 52, 78, -14)
            bruma(176, 20, -28, 112, 10)
        case (_, .lluvia):
            nube("nube-gris", 228, 4, 6, vaiven: 4)
            gotas([(-74, 88, 15), (-38, 117, 18), (2, 92, 15), (40, 121, 18), (78, 90, 15)])
        case (_, .tormenta):
            nube("nube-plomo", 236, 0, 1, vaiven: 4)
            // Un resplandor lento, sin destellos.
            Image("rayo").resizable().scaledToFit().frame(width: 58 * 2.2)
                .offset(x: 6, y: 105)
                .opacity(0.86 + 0.14 * sin(t * 0.9))
            gotas([(-74, 88, 15), (-38, 117, 18), (40, 121, 18), (78, 90, 15)])
        case (_, .nieve):
            nube("nube", 228, 4, 10, vaiven: 4)
            copos([(-80, 76, 13), (-44, 106, 17), (-8, 82, 12), (26, 115, 15), (58, 82, 17), (88, 106, 12), (-66, 127, 10), (6, 137, 11)])
        }
    }

    /// `ancho` es el de la nube; su imagen trae además un margen con la sombra.
    private func nube(_ imagen: String, _ ancho: CGFloat, _ x: CGFloat, _ y: CGFloat, vaiven: CGFloat) -> some View {
        Image(imagen)
            .resizable()
            .scaledToFit()
            .frame(width: ancho * 1.3)
            // Con el tema oscuro, las grises no tienen un dibujo aparte.
            .colorMultiply(paisaje.oscuro && (imagen == "nube-gris" || imagen == "nube-plomo") ? Color(white: 0.72) : .white)
            .offset(x: x + sin(t * 0.3) * vaiven, y: y)
    }

    private func bruma(_ ancho: CGFloat, _ alto: CGFloat, _ x: CGFloat, _ y: CGFloat, _ vaiven: CGFloat) -> some View {
        Image("bruma")
            .resizable()
            .frame(width: ancho, height: alto * 1.25)
            .colorMultiply(paisaje.oscuro ? Color(hex: 0xBECADE) : .white)
            .opacity(paisaje.oscuro ? 0.42 : 0.86)
            .offset(x: x + sin(t * 0.25) * vaiven, y: y)
    }

    private func gotas(_ todas: [(x: CGFloat, y: CGFloat, ancho: CGFloat)]) -> some View {
        ForEach(todas.indices, id: \.self) { i in
            let (baja, seVe) = caida(i, cada: 1.5, largo: 46)
            Image("gota").resizable().scaledToFit().frame(width: todas[i].ancho)
                .offset(x: todas[i].x, y: todas[i].y + baja)
                .opacity(seVe)
        }
    }

    private func copos(_ todos: [(x: CGFloat, y: CGFloat, ancho: CGFloat)]) -> some View {
        ForEach(todos.indices, id: \.self) { i in
            let (baja, seVe) = caida(i, cada: 5, largo: 58)
            Image("copo").resizable().scaledToFit().frame(width: todos[i].ancho)
                .offset(x: todos[i].x + sin(t * 0.8 + CGFloat(i)) * 4, y: todos[i].y + baja)
                .opacity(seVe)
        }
    }

    /// Cuánto ha bajado desde su lugar y qué tanto se ve: nace en la nube y se desvanece abajo.
    private func caida(_ i: Int, cada segundos: CGFloat, largo: CGFloat) -> (CGFloat, CGFloat) {
        guard t > 0 else { return (0, 1) }
        let vuelta = (t / segundos + CGFloat(i) * 0.38).truncatingRemainder(dividingBy: 1)
        return ((vuelta - 0.5) * largo, min(1, sin(vuelta * .pi) * 1.8))
    }
}
