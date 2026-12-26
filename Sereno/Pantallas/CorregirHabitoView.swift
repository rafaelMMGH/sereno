import SwiftData
import SwiftUI

/// Un mes de un hábito, para marcar o quitar los días que se pasaron. Nada cambia hasta guardar.
struct CorregirHabitoView: View {
    let actividad: Actividad
    let hoy: Dia

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @State private var mes: Dia
    /// Solo los que quedarían distintos de como están.
    @State private var cambios: [Dia: Bool] = [:]
    @State private var fallo = false

    init(actividad: Actividad, hoy: Dia) {
        self.actividad = actividad
        self.hoy = hoy
        _mes = State(initialValue: hoy.primeroDelMes())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("Toca los días en que sí lo hiciste.")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                        .multilineTextAlignment(.center)
                    CalendarioDelMes(mes: $mes, hasta: hoy) { celda($0) }
                    resumen
                }
                .padding(.horizontal, Tema.margen)
                .padding(.vertical, 14)
            }
            .scrollBounceBehavior(.basedOnSize)
            .alPie { BotonDeVidrio("Guardar cambios", accion: guardar).disabled(cambios.isEmpty) }
            .foregroundStyle(Tema.tinta)
            .background(Tema.fondo.ignoresSafeArea())
            .navigationTitle(actividad.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { BotonDeCerrar { cerrar() } } }
        }
        .interactiveDismissDisabled(!cambios.isEmpty)
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    private func quedaHecha(_ dia: Dia) -> Bool { cambios[dia] ?? actividad.hecha(dia) }

    private func celda(_ dia: Dia) -> some View {
        let hecha = quedaHecha(dia), futuro = dia > hoy
        let aMedias = !hecha && cambios[dia] == nil && actividad.cuenta(dia) > 0
        return Button { alternar(dia) } label: {
            Text(verbatim: "\(dia.numero)")
                .font(.system(size: 17, weight: futuro ? .regular : .semibold))
                .foregroundStyle(hecha ? Tema.sobreHecho : futuro ? Tema.apagado : Tema.tinta)
                .frame(maxWidth: 44, minHeight: 44)
                .background {
                    if !futuro { Circle().fill(hecha ? Tema.hecho : aMedias ? Tema.hecho.opacity(0.28) : Tema.superficie) }
                }
                .overlay { if dia == hoy { Circle().strokeBorder(Tema.tinta, lineWidth: 2) } }
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(futuro)
        .sensoryFeedback(.impact(weight: .light), trigger: hecha)
        .accessibilityLabel(dia.largo)
        .accessibilityValue(hecha ? "Hecha" : aMedias ? "A medias" : "Sin marcar")
    }

    private var resumen: some View {
        let veces = mes.suMes.count(where: quedaHecha)
        return VStack(alignment: .leading, spacing: 2) {
            Text("\(veces) veces en \(mes.mes)").texto(16, .semibold)
            Text("También puedes marcar días anteriores.").texto(14).foregroundStyle(Tema.secundario)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Tema.superficie, in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }

    private func alternar(_ dia: Dia) {
        let queda = !quedaHecha(dia)
        // Lo que quedó a medias también cambia al vaciarlo.
        let igual = queda == actividad.hecha(dia) && (queda || actividad.cuenta(dia) == 0)
        cambios[dia] = igual ? nil : queda
    }

    private func guardar() {
        do {
            try Diario(contexto: contexto).corregir(actividad, cambios)
            cerrar()
        } catch { fallo = true }
    }
}

#if DEBUG
#Preview {
    let contenedor = try! Demostracion.contenedor()
    CorregirHabitoView(actividad: try! contenedor.mainContext.fetch(FetchDescriptor<Actividad>())[0], hoy: .hoy()).modelContainer(contenedor)
}
#endif
