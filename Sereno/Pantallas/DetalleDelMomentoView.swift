import SwiftUI

/// Todo el momento en una lista, con sus nombres y sus últimos siete días. Se abre desde la esfera.
struct DetalleDelMomentoView: View {
    let momento: Momento
    let actividades: [Actividad]
    let dia: Dia
    let esperas: [UUID: Date]
    let marcar: (_ actividad: Actividad, _ hecha: Bool) -> Void
    let abrir: (Actividad) -> Void

    @Environment(\.accessibilityReduceMotion) private var menosMovimiento

    var body: some View {
        Hoja {
            VStack(alignment: .leading, spacing: 8) {
                Text("Tu \(momento.nombre.conMinuscula)")
                    .texto(22, .semibold)
                    .accessibilityAddTraits(.isHeader)
                ForEach(actividades) { fila($0) }
            }
        }
        .presentationDragIndicator(.visible)
        .foregroundStyle(Tema.tinta)
    }

    private func fila(_ actividad: Actividad) -> some View {
        let hecha = actividad.hecha(dia)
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
                Circulito(hecha: hecha)
                    .animation(menosMovimiento ? nil : .bouncy(duration: 0.35), value: hecha)
            }
            .padding(.vertical, 9)
            .frame(minHeight: 62)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(actividad.nombre)
        .accessibilityValue(hecha ? "Hecha" : "Sin marcar")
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
        .sensoryFeedback(.impact(weight: .light), trigger: hecha)
    }

    private func nota(_ actividad: Actividad) -> String? {
        if let espera = esperas[actividad.id] { return String(localized: "Aviso \(Espera.aLas(espera))") }
        return actividad.esHabito ? nil : String(localized: "Solo por hoy")
    }
}

private struct Circulito: View {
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

/// Los últimos siete días en una línea: azul si se hizo, gris si no, tenue si no tocaba.
struct SieteDias: View {
    let semana: [Huella]
    var ancho: CGFloat = 15
    var alto: CGFloat = 5

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(semana.enumerated()), id: \.offset) { _, huella in
                Capsule()
                    .fill(huella == .hecha ? Tema.hecho : Tema.apagado)
                    .opacity(huella == .hecha ? 1 : huella == .pendiente ? 0.4 : 0.18)
                    .frame(width: ancho, height: alto)
            }
        }
    }
}
