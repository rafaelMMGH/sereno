import SwiftData
import SwiftUI

/// Lo que se puede hacer con una actividad sin entrar a ella.
enum Gestion: Identifiable, Hashable {
    case editar(UUID), ordenar(UUID), eliminar(UUID), pausar(UUID)

    var id: Self { self }

    var actividad: UUID {
        switch self {
        case .editar(let id), .ordenar(let id), .eliminar(let id), .pausar(let id): id
        }
    }
}

extension View {
    /// El menú del sistema al mantener pulsado: desde iOS 26 es de vidrio y nace de lo que se tocó.
    /// `titulo` solo hace falta si lo que se mantiene pulsado no dice qué es.
    func menuDeActividad(
        _ actividad: Actividad,
        titulo: String = "",
        radio: CGFloat,
        gestionar: @escaping (Gestion) -> Void
    ) -> some View {
        contentShape(.contextMenuPreview, .rect(cornerRadius: radio))
            .contextMenu {
                Section(titulo) {
                    Button("Editar", systemImage: "pencil") { gestionar(.editar(actividad.id)) }
                    // Lo de «Solo por hoy» va siempre después de los hábitos.
                    if actividad.esHabito { Button("Ordenar", systemImage: "arrow.up.arrow.down") { gestionar(.ordenar(actividad.id)) } }
                    Button("Eliminar", systemImage: "trash", role: .destructive) { gestionar(.eliminar(actividad.id)) }
                }
            }
    }

    /// Las hojas que abre ese menú.
    func hojasDeGestion(_ gestion: Binding<Gestion?>, hoy: Dia) -> some View {
        modifier(HojasDeGestion(gestion: gestion, hoy: hoy))
    }
}

private struct HojasDeGestion: ViewModifier {
    @Binding var gestion: Gestion?
    let hoy: Dia

    @Environment(\.modelContext) private var contexto
    @Query private var actividades: [Actividad]
    /// Lo que sigue cuando la hoja termine de cerrarse: así se ve cómo se va lo que se eliminó.
    @State private var alCerrar: Gestion?
    @State private var fallo = false

    func body(content: Content) -> some View {
        content
            .sheet(item: $gestion, onDismiss: seguir) { gestion in
                // Se busca cada vez, porque los datos se vuelven a abrir cuando cambian desde un widget.
                if let actividad = actividades.first(where: { $0.id == gestion.actividad }) {
                    hoja(gestion, actividad)
                }
            }
            .alert("No se pudo guardar", isPresented: $fallo) {} message: {
                Text("Inténtalo de nuevo.")
            }
    }

    @ViewBuilder
    private func hoja(_ gestion: Gestion, _ actividad: Actividad) -> some View {
        let id = actividad.id
        switch gestion {
        case .editar:
            FormularioView(
                cambiar: actividad, ancla: actividades.first { $0.id == actividad.despuesDe }, hoy: hoy,
                alQuitar: { cerrar(y: .eliminar(id)) }, alPreferirPausa: { cerrar(y: .pausar(id)) }
            )
        case .ordenar:
            OrdenarView(hoy: hoy, momento: actividad.todoElDia ? nil : actividad.momento)
        case .eliminar:
            QuitarView(
                actividad: actividad, hoy: hoy,
                quitar: { cerrar(y: .eliminar(id)) }, pausar: { cerrar(y: .pausar(id)) }
            )
        case .pausar:
            PausarView(actividad: actividad, hoy: hoy)
        }
    }

    private func cerrar(y despues: Gestion) {
        alCerrar = despues
        gestion = nil
    }

    private func seguir() {
        guard let despues = alCerrar else { return }
        alCerrar = nil
        guard case .eliminar(let id) = despues else { return gestion = despues }
        guard let actividad = actividades.first(where: { $0.id == id }) else { return }
        do {
            try withAnimation(.smooth(duration: 0.35)) { try Diario(contexto: contexto).quitar(actividad) }
        } catch {
            fallo = true
        }
    }
}
