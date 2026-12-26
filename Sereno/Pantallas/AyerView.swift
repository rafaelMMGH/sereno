import SwiftData
import SwiftUI

/// Para marcar lo que se pasó ayer.
struct AyerView: View {
    let dia: Dia

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Query private var actividades: [Actividad]
    @State private var fallo = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ayer, \(dia.corto)")
                        .texto(28, .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text("¿Se te pasó marcar algo? Tócalo.")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                }
                ForEach(Momento.allCases) { momento in
                    let lista = Lista(actividades, momento: momento, dia: dia).todas
                    if !lista.isEmpty { grupo(momento, lista) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tema.margen)
            .padding(.top, 32)
            .padding(.bottom, 10)
        }
        .scrollBounceBehavior(.basedOnSize)
        .alPie { BotonDeVidrio("Listo") { cerrar() } }
        .foregroundStyle(Tema.tinta)
        .background(Tema.fondo.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    private func grupo(_ momento: Momento, _ lista: [Actividad]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(momento.nombre)
                .texto(13, .semibold)
                .foregroundStyle(Tema.secundario)
                .accessibilityAddTraits(.isHeader)
            Renglones {
                ForEach(lista) { actividad in
                    ficha(actividad)
                }
            }
        }
    }

    private func ficha(_ actividad: Actividad) -> some View {
        let hecha = actividad.hecha(dia)
        return Button {
            do { try Diario(contexto: contexto).alternar(actividad, en: dia) } catch { fallo = true }
        } label: {
            HStack(spacing: 6) {
                Text(actividad.nombre).texto(15, .medium)
                if hecha { Check(15) }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .foregroundStyle(hecha ? Tema.sobreHecho : Tema.tinta)
            .background(hecha ? Tema.hecho : Tema.superficie, in: .capsule)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: hecha)
        .accessibilityAddTraits(hecha ? .isSelected : [])
    }
}

#if DEBUG
#Preview {
    AyerView(dia: .hoy().sumando(-1))
        .modelContainer(try! Demostracion.contenedor())
}
#endif
