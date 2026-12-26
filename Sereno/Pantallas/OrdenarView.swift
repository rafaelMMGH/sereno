import SwiftData
import SwiftUI

/// Los hábitos de los tres momentos en una sola lista, para acomodarlos arrastrando o pasarlos a otro momento.
struct OrdenarView: View {
    let hoy: Dia
    /// Dónde empieza a la vista. Sin valor, en lo de todo el día.
    let momento: Momento?

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Environment(\.colorScheme) private var tema
    @Query(sort: \Actividad.orden) private var actividades: [Actividad]
    @State private var fallo = false

    /// Los títulos van en la misma lista que los hábitos: así se puede arrastrar de un momento a otro.
    private enum Renglon: Identifiable {
        case titulo(Momento?), habito(Actividad), vacio(Momento?)

        var id: String {
            switch self {
            case .titulo(let momento): "titulo-\(momento?.rawValue ?? "todo")"
            case .habito(let actividad): actividad.id.uuidString
            case .vacio(let momento): "vacio-\(momento?.rawValue ?? "todo")"
            }
        }
    }

    private var renglones: [Renglon] {
        let habitos = actividades.filter(\.esHabito), deTodoElDia = habitos.filter(\.todoElDia)
        var renglones: [Renglon] = []
        for momento in Momento.allCases {
            let suyos = habitos.filter { !$0.todoElDia && $0.momento == momento }
            renglones.append(.titulo(momento))
            renglones += suyos.isEmpty ? [.vacio(momento)] : suyos.map(Renglon.habito)
        }
        return deTodoElDia.isEmpty ? renglones : renglones + [.titulo(nil)] + deTodoElDia.map(Renglon.habito)
    }

    var body: some View {
        let renglones = renglones
        NavigationStack {
            ScrollViewReader { lector in
                List {
                    Text("Arrastra para ordenar o cambiar de momento.")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .suelto()
                    ForEach(Array(renglones.enumerated()), id: \.element.id) { i, renglon in
                        switch renglon {
                        case .titulo(let momento): titulo(momento).suelto().moveDisabled(true)
                        case .vacio: vacio.suelto().moveDisabled(true)
                        case .habito(let actividad):
                            fila(actividad)
                                .listRowInsets(EdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 8))
                                .listRowSeparator(.hidden)
                                .listRowBackground(fondo(primera: !esHabito(renglones, i - 1), ultima: !esHabito(renglones, i + 1)))
                        }
                    }
                    .onMove { mover(renglones, $0, $1) }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .contentMargins(.horizontal, Tema.margen, for: .scrollContent)
                .environment(\.defaultMinListRowHeight, 10)
                .environment(\.editMode, .constant(.active))
                .onAppear { if momento != .manana { lector.scrollTo(Renglon.titulo(momento).id, anchor: .top) } }
            }
            .foregroundStyle(Tema.tinta)
            .background(Tema.fondo.ignoresSafeArea())
            .navigationTitle("Ordenar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } }
            }
        }
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    private func esHabito(_ renglones: [Renglon], _ i: Int) -> Bool {
        guard renglones.indices.contains(i), case .habito = renglones[i] else { return false }
        return true
    }

    private func titulo(_ momento: Momento?) -> some View {
        HStack(spacing: 8) {
            if let momento {
                Image(Paisaje.deHoy(momento, tema: tema).icono)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
            }
            Text(momento?.nombre ?? String(localized: "Todo el día"))
                .texto(16, .semibold)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    private var vacio: some View {
        Text("Arrastra aquí")
            .texto(15)
            .foregroundStyle(Tema.secundario)
            .frame(maxWidth: .infinity, minHeight: 52)
            .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(Tema.apagado, style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])) }
    }

    private func fila(_ actividad: Actividad) -> some View {
        HStack(spacing: 14) {
            ObjetoEnDisco(objeto: actividad.objeto, disco: 40, lado: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(actividad.nombre).texto(16, .medium)
                if let nota = nota(actividad) { Text(nota).texto(13).foregroundStyle(Tema.secundario) }
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func nota(_ actividad: Actividad) -> String? {
        if actividad.pausa(en: hoy) != nil { return String(localized: "En pausa") }
        return actividades.first { $0.id == actividad.despuesDe }.map { String(localized: "Después de \($0.nombre.enFrase)") }
    }

    private func fondo(primera: Bool, ultima: Bool) -> some View {
        UnevenRoundedRectangle(
            topLeadingRadius: primera ? 26 : 0, bottomLeadingRadius: ultima ? 26 : 0,
            bottomTrailingRadius: ultima ? 26 : 0, topTrailingRadius: primera ? 26 : 0
        )
        .fill(Tema.superficie)
    }

    private func mover(_ antes: [Renglon], _ cuales: IndexSet, _ destino: Int) {
        var renglones = antes
        renglones.move(fromOffsets: cuales, toOffset: destino)
        // Arriba del primer título también es la mañana.
        var grupos: [(momento: Momento?, habitos: [Actividad])] = [(.manana, [])]
        for renglon in renglones {
            switch renglon {
            case .titulo(let momento): if momento != .manana { grupos.append((momento, [])) }
            case .habito(let actividad): grupos[grupos.count - 1].habitos.append(actividad)
            case .vacio: break
            }
        }
        do { try Diario(contexto: contexto).ordenar(grupos) } catch { fallo = true }
    }
}

private extension View {
    /// Un renglón que no es parte de una tarjeta.
    func suelto() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

#if DEBUG
#Preview {
    OrdenarView(hoy: .hoy(), momento: .manana).modelContainer(try! Demostracion.contenedor())
}
#endif
