import SwiftData
import SwiftUI

/// Elige hasta cuándo se pausa un hábito.
struct PausarView: View {
    let actividad: Actividad
    let hoy: Dia

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @State private var plazo = Plazo.semana
    @State private var fallo = false

    private enum Plazo: String, CaseIterable {
        case semana = "Una semana"
        case mes = "Un mes"
        case abierto = "Hasta que yo quiera"

        func vuelve(_ hoy: Dia) -> Dia? {
            switch self {
            case .semana: hoy.sumando(7)
            case .mes: hoy.unMesDespues
            case .abierto: nil
            }
        }
    }

    var body: some View {
        Hoja {
            VStack(alignment: .leading, spacing: 0) {
                Text("Pausar \(actividad.nombre)")
                    .texto(20, .semibold)
                    .accessibilityAddTraits(.isHeader)
                Text("No aparecerá en tu día ni en los avisos." + seQuedan)
                    .texto(15)
                    .foregroundStyle(Tema.secundario)
                    .padding(.top, 8)
                    .padding(.bottom, 20)
                VStack(spacing: 8) {
                    ForEach(Plazo.allCases, id: \.self) { opcion($0) }
                }
                BotonDeVidrio("Pausar", .principal(Tema.hecho, texto: Tema.sobreHecho), accion: pausar)
                    .padding(.top, 20)
                BotonDeTexto("Cancelar", color: Tema.tinta) { cerrar() }
                    .padding(.top, 6)
            }
            .foregroundStyle(Tema.tinta)
        }
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    private var seQuedan: String {
        switch actividad.veces {
        case 0: ""
        case 1: " La vez que lo marcaste se queda."
        default: " Tus \(actividad.veces) veces se quedan."
        }
    }

    private func opcion(_ opcion: Plazo) -> some View {
        let elegida = opcion == plazo
        return Button { plazo = opcion } label: {
            ViewThatFits(in: .horizontal) {
                HStack {
                    titulo(opcion)
                    Spacer()
                    nota(opcion)
                }
                VStack(alignment: .leading) {
                    titulo(opcion)
                    nota(opcion)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .foregroundStyle(elegida ? Tema.fondo : Tema.tinta)
            .background(elegida ? Tema.tinta : Tema.tinta.opacity(0.1), in: .rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(elegida ? .isSelected : [])
    }

    private func titulo(_ opcion: Plazo) -> some View {
        Text(opcion.rawValue).texto(15, .semibold)
    }

    @ViewBuilder
    private func nota(_ opcion: Plazo) -> some View {
        if let vuelve = opcion.vuelve(hoy) {
            Text("vuelve el \(vuelve.breve)").texto(13, .medium)
        }
    }

    private func pausar() {
        do {
            try Diario(contexto: contexto).pausar(actividad, hoy: hoy, vuelve: plazo.vuelve(hoy))
            cerrar()
        } catch {
            fallo = true
        }
    }
}
