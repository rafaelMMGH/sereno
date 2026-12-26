import SwiftUI

/// Las columnas de un periodo. Tocar una dice cuánto se hizo ahí.
struct GraficaDeColumnas: View {
    let columnas: [Columna]
    /// Aún no hay ninguna marca: todas esperan.
    let sinMarcas: Bool
    @Binding var tocada: Int?

    var body: some View {
        // Los meses se acumulan: cuando ya no caben, se recorren y el más reciente queda a la vista.
        // Con este ancho asoma media columna, para que se note que hay más.
        if columnas.count > 7 {
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(columnas) { columna($0).frame(width: 43) } }
            }
            .defaultScrollAnchor(.trailing)
            .scrollIndicators(.hidden)
        } else {
            HStack(spacing: 8) { ForEach(columnas) { columna($0).frame(maxWidth: 76) } }
                .frame(maxWidth: .infinity)
        }
    }

    private func columna(_ columna: Columna) -> some View {
        let elegida = tocada == columna.id
        let resaltada = columna.actual || elegida
        return Button { tocada = elegida ? nil : columna.id } label: {
            VStack(spacing: 8) {
                Barra(columna: columna, espera: sinMarcas)
                Text(columna.rotulo)
                    .texto(13, resaltada ? .bold : .medium)
                    .foregroundStyle(resaltada ? Tema.tinta : Tema.gris)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // Como una sola pieza: si no, las rayas se verían a través.
        .compositingGroup()
        .opacity(tocada == nil || elegida ? 1 : 0.42)
        .accessibilityLabel(columna.nombre)
        .accessibilityValue(columna.cuenta.tocaban == 0 ? String(localized: "Nada que contar") : columna.cuenta.texto)
        .accessibilityAddTraits(elegida ? .isSelected : [])
    }

    private struct Barra: View {
        let columna: Columna
        let espera: Bool

        @Environment(\.accessibilityReduceMotion) private var menosMovimiento

        private static let alto: CGFloat = 188

        var body: some View {
            let forma = RoundedRectangle(cornerRadius: 13)
            let lleno = Self.alto * (columna.cuenta.parte ?? 0)
            // El valor va dentro; si no cabe, justo encima.
            let valor = lleno >= 30 ? lleno - 27 : lleno + 3
            ZStack(alignment: .bottom) {
                // Sin rayas, los días en que no había nada que hacer.
                if columna.cuenta.tocaban > 0 || espera { Rayas() } else { Color.clear }
                forma
                    .fill(LinearGradient(colors: [Tema.hecho, Tema.columnaAbajo], startPoint: .top, endPoint: .bottom))
                    .frame(height: lleno)
                if let porCiento = columna.cuenta.porCiento, !columna.sinEmpezar, !espera {
                    Text("\(porCiento)%")
                        .texto(12, .bold)
                        .foregroundStyle(Color(hex: 0x161A2B))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 3)
                        .frame(maxWidth: .infinity)
                        .frame(height: 24)
                        .background(.white, in: .capsule)
                        .shadow(color: .black.opacity(0.14), radius: 2, y: 1)
                        .padding(.horizontal, 2)
                        .offset(y: -valor)
                }
            }
            .frame(height: Self.alto)
            .frame(maxWidth: .infinity)
            .clipShape(forma)
            .overlay { forma.strokeBorder(Tema.bordeDePista, lineWidth: lleno > 0 ? 0 : 1) }
            .animation(menosMovimiento ? nil : .smooth(duration: 0.35), value: columna)
        }
    }
}

/// La semana de un hábito: su dibujo los días que se hizo.
struct FichasDeLaSemana: View {
    let registro: Registro
    let dias: [Int]
    let hoy: Int

    var body: some View {
        HStack(alignment: .top, spacing: 2) {
            ForEach(dias, id: \.self) { dia in
                let huella = registro.huella(dia)
                VStack(spacing: 8) {
                    // El círculo manda el tamaño: el dibujo no debe moverlo.
                    Circle()
                        .fill(.clear)
                        .frame(maxWidth: 42)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { ficha(huella, dia) }
                    Text(dia == hoy ? String(localized: "Hoy") : FechaCivil.semana(dia).inicial)
                        .texto(13, dia == hoy ? .bold : .medium)
                        .foregroundStyle(dia == hoy ? Tema.tinta : Tema.gris)
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(dia == hoy ? String(localized: "Hoy") : FechaCivil.semana(dia).nombre.conMayuscula)
                .accessibilityValue(huella.nombre)
            }
        }
    }

    @ViewBuilder
    private func ficha(_ huella: Huella, _ dia: Int) -> some View {
        let esHoy = dia == hoy
        switch huella {
        case .hecha:
            Image(registro.objeto)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(4)
                .background(Tema.discoDeRitmo, in: .circle)
                .padding(2.5)
                .overlay { Circle().strokeBorder(Tema.hecho, lineWidth: 2.5) }
        case .aMedias:
            Color.clear.overlay { Anillo(parte: registro.parte(dia), grueso: 4) }
        case .pendiente:
            Rayas(grueso: 2, paso: 8)
                .clipShape(.circle)
                .overlay { Circle().strokeBorder(esHoy ? Tema.hecho : Tema.bordeDePista, lineWidth: esHoy ? 2 : 1) }
        case .descanso:
            Color.clear.overlay { Capsule().fill(Tema.gris).frame(width: 12, height: 3) }
        }
    }
}

/// Las últimas cuatro semanas de un hábito.
struct CalendarioDelHabito: View {
    let registro: Registro
    let dias: [Int]
    let hoy: Int

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(dias.prefix(7), id: \.self) { dia in
                    Text(FechaCivil.semana(dia).inicial)
                        .texto(13)
                        .foregroundStyle(Tema.gris)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(Array(stride(from: 0, to: dias.count, by: 7)), id: \.self) { i in
                HStack(spacing: 0) {
                    ForEach(dias[i..<min(i + 7, dias.count)], id: \.self) { cuadro($0).frame(maxWidth: .infinity) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Últimas cuatro semanas")
        .accessibilityValue("\(dias.count(where: registro.hecho)) días hechos")
    }

    private func cuadro(_ dia: Int) -> some View {
        let huella = registro.huella(dia)
        return Text(verbatim: "\(FechaCivil(dia).dia)")
            .texto(14, .semibold)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(huella == .hecha ? Tema.sobreHecho : huella == .descanso ? Tema.gris : Tema.tinta)
            .frame(width: 34, height: 34)
            .background {
                switch huella {
                case .hecha: Circle().fill(Tema.hecho)
                case .aMedias: Circle().fill(Tema.hecho.opacity(0.28))
                case .pendiente: Rayas(grueso: 2, paso: 8).clipShape(.circle)
                case .descanso: Color.clear
                }
            }
            .overlay {
                if huella == .pendiente {
                    Circle().strokeBorder(dia == hoy ? Tema.hecho : Tema.bordeDePista, lineWidth: dia == hoy ? 2 : 1)
                }
            }
    }
}

/// Un hábito hoy: o se hizo, o todavía no.
struct FichaDeHoy: View {
    let registro: Registro
    let hoy: Int

    var body: some View {
        Image(registro.objeto)
            .resizable()
            .interpolation(.high)
            .frame(width: 92, height: 92)
            .frame(width: 128, height: 128)
            .background(Tema.discoDeRitmo, in: .circle)
            .padding(5)
            .overlay { Anillo(parte: registro.parte(hoy), grueso: 5) }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

/// Los hábitos de una etapa, hoy.
struct RejillaDeHoy: View {
    let registros: [Registro]
    let hoy: Int
    let ver: (Registro) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 6, alignment: .top)], spacing: 14) {
            ForEach(registros) { registro in
                let huella = registro.huella(hoy)
                let estado = registro.enPausa != nil ? String(localized: "En pausa") : huella.nombre
                Button { ver(registro) } label: {
                    VStack(spacing: 6) {
                        ObjetoEnDisco(objeto: registro.objeto, disco: 46, lado: 38, fondo: Tema.discoDeRitmo)
                            .padding(7)
                            .overlay { Anillo(parte: registro.parte(hoy), grueso: 4) }
                        VStack(spacing: 1) {
                            Text(registro.nombre).texto(13).multilineTextAlignment(.center)
                            Text(estado).texto(13).foregroundStyle(Tema.gris)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(registro.nombre)
                .accessibilityValue(estado)
            }
        }
    }
}

extension Tema {
    /// El círculo de cada objeto. También es claro en oscuro: hay objetos muy oscuros.
    static let discoDeRitmo = Color(claro: 0xFFFFFF, oscuro: 0xE3ECFB)
}

extension Huella {
    var nombre: String { String(localized: texto) }

    private var texto: String.LocalizationValue {
        switch self {
        case .hecha: "Hecha"
        case .aMedias: "A medias"
        case .pendiente: "Sin marcar"
        case .descanso: "Descansa"
        }
    }
}
