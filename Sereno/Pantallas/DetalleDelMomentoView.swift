import SwiftUI

/// Todo el momento en una lista, con sus nombres y sus últimos siete días. Se abre desde la esfera.
struct DetalleDelMomentoView: View {
    let momento: Momento
    let actividades: [Actividad]
    let dia: Dia
    let esperas: [UUID: Date]
    /// Una vez más o una menos.
    let marcar: (_ actividad: Actividad, _ adelante: Bool) -> Void
    let abrir: (Actividad) -> Void

    @Environment(\.accessibilityReduceMotion) private var menosMovimiento

    @State private var ordenando = false

    var body: some View {
        Hoja {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Text("Tu \(momento.nombre.conMinuscula)")
                        .texto(22, .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if actividades.contains(where: \.esHabito) { ordenar }
                }
                ForEach(actividades) { fila($0) }
            }
        }
        .presentationDragIndicator(.visible)
        .foregroundStyle(Tema.tinta)
        .sheet(isPresented: $ordenando) { OrdenarView(hoy: dia, momento: momento) }
    }

    private var ordenar: some View {
        Button { ordenando = true } label: {
            Label("Ordenar", systemImage: "arrow.up.arrow.down")
                .texto(15, .medium)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .control()
        }
        .buttonStyle(.plain)
    }

    private func fila(_ actividad: Actividad) -> some View {
        let hecha = actividad.hecha(dia), cuenta = actividad.cuenta(dia), meta = actividad.meta(dia)
        // El botón de menos va encima, porque hace otra cosa.
        let conMenos = meta > 1 && cuenta > 0
        let semana = actividad.esHabito ? actividad.semana(hasta: dia) : nil
        return Button { marcar(actividad, !hecha) } label: {
            HStack(spacing: 12) {
                ObjetoEnDisco(objeto: actividad.objeto, disco: 44, lado: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(actividad.nombre).texto(16, .medium).multilineTextAlignment(.leading)
                    if let nota = nota(actividad) { Text(nota).texto(13).foregroundStyle(Tema.secundario) }
                    // El lugar de los siete días, que van encima porque abren otra cosa.
                    if semana != nil { Color.clear.frame(width: 1, height: 9) }
                }
                Spacer(minLength: 0)
                if conMenos { Color.clear.frame(width: 44, height: 1) }
                if meta > 1, !hecha {
                    Text(verbatim: "\(cuenta)/\(meta)")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 42, height: 42)
                        .overlay { Anillo(parte: Double(cuenta) / Double(meta), grueso: 4) }
                        .padding(.trailing, -7)
                } else {
                    Circulito(hecha: hecha)
                        .animation(menosMovimiento ? nil : .bouncy(duration: 0.35), value: hecha)
                }
            }
            .padding(.vertical, 9)
            .frame(minHeight: 62)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(actividad.nombre)
        .accessibilityValue(hecha ? String(localized: "Hecha") : meta > 1 ? String(localized: "\(cuenta) de \(meta)") : String(localized: "Sin marcar"))
        .accessibilityHint(nota(actividad) ?? "")
        .accessibilityAddTraits(hecha ? .isSelected : [])
        .overlay(alignment: .bottomLeading) {
            if let semana {
                Button { abrir(actividad) } label: {
                    SieteDias(semana: semana)
                        .padding(.trailing, 10)
                        .padding(.bottom, 9)
                        .padding(.top, 10)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.leading, 56)
                .accessibilityLabel("Ver el hábito \(actividad.nombre)")
                .accessibilityValue("\(semana.count { $0 == .hecha }) de los últimos 7 días")
            }
        }
        .overlay(alignment: .trailing) {
            if conMenos {
                Button { marcar(actividad, false) } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .control()
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.trailing, hecha ? 38 : 45)
                .accessibilityLabel("Quitar una de \(actividad.nombre)")
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: cuenta)
    }

    private func nota(_ actividad: Actividad) -> String? {
        if let espera = esperas[actividad.id] { return String(localized: "Aviso \(Espera.aLas(espera))") }
        if let semana = actividad.textoDeLaSemana(hoy: dia) { return semana.titulo }
        return actividad.esHabito ? nil : String(localized: "Solo por hoy")
    }
}

struct Circulito: View {
    let hecha: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(Tema.apagado, lineWidth: 2).opacity(hecha ? 0 : 1)
            Circle().fill(Tema.hecho).scaleEffect(hecha ? 1 : 0.4).opacity(hecha ? 1 : 0)
            Check(17).foregroundStyle(Tema.sobreHecho).opacity(hecha ? 1 : 0)
        }
        .frame(width: 28, height: 28)
    }
}

/// Los últimos siete días en una línea: azul si se hizo, azul claro si quedó a medias, gris si no, tenue si no tocaba.
struct SieteDias: View {
    let semana: [Huella]
    var ancho: CGFloat = 15
    var alto: CGFloat = 5

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(semana.enumerated()), id: \.offset) { _, huella in
                Capsule()
                    .fill(huella == .hecha || huella == .aMedias ? Tema.hecho : Tema.apagado)
                    .opacity(huella == .hecha ? 1 : huella == .aMedias ? 0.45 : huella == .pendiente ? 0.4 : 0.18)
                    .frame(width: ancho, height: alto)
            }
        }
    }
}
