import SwiftUI

/// En lo que se basa una idea, dibujado.
struct EvidenciaDeIdea: View {
    let idea: Idea

    var body: some View {
        Group {
            switch idea.cambio {
            case .momento(let otro, let veces): HorasDeIdea(suyo: idea.momento, otro: otro, veces: veces)
            case .veces(let cuantas, let meta): veces(cuantas, meta)
            case .porSemana(_, let semanas): porSemana(semanas)
            case .despues(_, _, let objeto, let justo, let total): despues(objeto, justo, total)
            case .pausar(_, let dias): cuadros(dias)
            case .nueva: etapas
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(descripcion)
    }

    private var descripcion: String {
        switch idea.cambio {
        case .momento, .veces, .pausar, .nueva: idea.detalle
        case .porSemana(_, let semanas):
            String(localized: "Últimas cuatro semanas") + ": " + semanas.map { String(localized: "\($0.count(where: \.self)) veces") }.enLista
        case .despues(_, _, _, let justo, let total): String(localized: "\(justo) de \(total)")
        }
    }

    /// Las que se alcanzan, llenas; las que sobran, apenas marcadas.
    private func veces(_ cuantas: Int, _ meta: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<meta, id: \.self) { i in
                Circle()
                    .fill(i < cuantas ? Tema.discoDeRitmo : .clear)
                    .overlay {
                        if i < cuantas {
                            Image(idea.objeto).resizable().interpolation(.high).scaledToFit().padding(5)
                        } else {
                            Circle().strokeBorder(Tema.gris, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        }
                    }
                    .frame(maxWidth: 48)
                    .aspectRatio(1, contentMode: .fit)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func porSemana(_ semanas: [[Bool]]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(semanas.enumerated()), id: \.offset) { i, semana in
                if i > 0 { Spacer(minLength: 6) }
                VStack(spacing: 7) {
                    HStack(spacing: 2) {
                        ForEach(Array(semana.enumerated()), id: \.offset) { _, hecho in
                            Capsule().fill(hecho ? Tema.hecho : Tema.anillo).frame(width: 8, height: 22)
                        }
                    }
                    Text("\(semana.count(where: \.self)) veces").texto(13, .semibold).foregroundStyle(Tema.gris).lineLimit(1).fixedSize()
                }
            }
        }
    }

    private func despues(_ objeto: String, _ justo: Int, _ total: Int) -> some View {
        HStack(spacing: 14) {
            ObjetoEnDisco(objeto: objeto, disco: 52, lado: 44, fondo: Tema.discoDeRitmo)
            VStack(spacing: 4) {
                Text("\(justo) de \(total)").texto(14, .bold)
                Flecha()
                    .stroke(Tema.hecho, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(height: 10)
            }
            .frame(maxWidth: 120)
            ObjetoEnDisco(objeto: idea.objeto, disco: 52, lado: 44, fondo: Tema.discoDeRitmo)
        }
        .frame(maxWidth: .infinity)
    }

    private func cuadros(_ dias: [Bool]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 14), spacing: 6) {
            ForEach(Array(dias.enumerated()), id: \.offset) { _, hecho in
                RoundedRectangle(cornerRadius: 6).fill(hecho ? Tema.hecho : Tema.anillo).frame(height: 20)
            }
        }
    }

    private var etapas: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(Etapa.allCases) { etapa in
                VStack(alignment: .leading, spacing: 8) {
                    Capsule().fill(Tema.hecho).frame(height: 8)
                    Text(etapa.nombre)
                        .texto(13, etapa == .yaEsTuyo ? .bold : .medium)
                        .foregroundStyle(etapa == .yaEsTuyo ? Tema.tinta : Tema.gris)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private struct Flecha: Shape {
        func path(in r: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: r.minX, y: r.midY))
                p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
                p.move(to: CGPoint(x: r.maxX - 5, y: r.minY))
                p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
                p.addLine(to: CGPoint(x: r.maxX - 5, y: r.maxY))
            }
        }
    }
}

/// Un punto por cada vez, a la hora en que se marcó, con el momento que se propone resaltado.
private struct HorasDeIdea: View {
    let suyo: Momento
    let otro: Momento
    let veces: [Idea.Vez]

    /// De qué hora a qué hora va cada momento en el dibujo.
    private static func horas(_ momento: Momento) -> ClosedRange<Double> {
        switch momento {
        case .manana: 4...12
        case .tarde: 12...19
        case .noche: 19...25
        }
    }

    private static let punto: CGFloat = 11, paso: CGFloat = 13, alto: CGFloat = 60

    /// Los que se ven: del más temprano al más tardío de los que tienen algo.
    private var momentos: [Momento] {
        let conAlgo = Set(veces.map(\.momento)).union([suyo, otro])
        let todos = Momento.allCases
        return Array(todos[todos.firstIndex(where: conAlgo.contains)!...todos.lastIndex(where: conAlgo.contains)!])
    }

    var body: some View {
        let momentos = momentos
        let desde = Self.horas(momentos.first!).lowerBound, hasta = Self.horas(momentos.last!).upperBound
        GeometryReader { marco in
            let ancho = marco.size.width
            let lugar = { (hora: Double) -> CGFloat in ancho * (min(max(hora, desde), hasta) - desde) / (hasta - desde) }
            let suyas = Self.horas(otro)
            RoundedRectangle(cornerRadius: 12)
                .fill(Tema.hecho.opacity(0.14))
                .frame(width: lugar(suyas.upperBound) - lugar(suyas.lowerBound), height: Self.alto)
                .offset(x: lugar(suyas.lowerBound))
            Rectangle().fill(Tema.division).frame(height: 1).offset(y: Self.alto)
            ForEach(Array(puntos(ancho, lugar).enumerated()), id: \.offset) { _, uno in
                Circle()
                    .fill(uno.momento == otro ? Tema.hecho : Tema.apagado)
                    .frame(width: Self.punto, height: Self.punto)
                    .position(uno.lugar)
            }
            ForEach(momentos) { momento in
                Text(momento.nombre)
                    .texto(13, momento == otro ? .semibold : .regular)
                    .foregroundStyle(momento == otro ? Tema.enlace : Tema.gris)
                    .fixedSize()
                    .offset(x: lugar(Self.horas(momento).lowerBound) + (momento == otro ? 6 : 2), y: Self.alto + 4)
            }
        }
        .frame(height: Self.alto + 24)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Se apilan hasta cuatro; los que ya no caben van al lado más cercano.
    private func puntos(_ ancho: CGFloat, _ lugar: (Double) -> CGFloat) -> [(lugar: CGPoint, momento: Momento)] {
        var pilas: [Int: Int] = [:]
        let columnas = max(Int(ancho / Self.paso), 1)
        return veces.sorted { $0.hora < $1.hora }.map { vez in
            let suya = min(max(Int(lugar(vez.hora) / Self.paso), 0), columnas - 1)
            // De su propio momento: un punto no debe parecer de otro.
            let suyas = Self.horas(vez.momento)
            let caben = Int((lugar(suyas.lowerBound) / Self.paso).rounded(.up))...max(Int(lugar(suyas.upperBound) / Self.paso) - 1, Int((lugar(suyas.lowerBound) / Self.paso).rounded(.up)))
            let columna = (0..<columnas).flatMap { [suya + $0, suya - $0] }
                .first { caben.contains($0) && pilas[$0, default: 0] < 4 } ?? suya
            let piso = pilas[columna, default: 0]
            pilas[columna] = piso + 1
            return (CGPoint(x: (CGFloat(columna) + 0.5) * Self.paso, y: Self.alto - 9 - CGFloat(piso) * Self.paso), vez.momento)
        }
    }
}
