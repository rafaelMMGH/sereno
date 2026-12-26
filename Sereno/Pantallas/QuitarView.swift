import SwiftUI

/// Confirma antes de borrar una actividad con su historial. Si es un hábito, ofrece pausarlo.
struct QuitarView: View {
    let actividad: Actividad
    let hoy: Dia
    let quitar: () -> Void
    let pausar: () -> Void

    @Environment(\.dismiss) private var cerrar

    var body: some View {
        // Al borrarlo, la hoja aún se está cerrando.
        if actividad.modelContext != nil {
            let sePuedePausar = actividad.esHabito && actividad.pausa(en: hoy) == nil
            Hoja {
                VStack(alignment: .leading, spacing: 0) {
                    Text("¿Eliminar \(actividad.nombre)?")
                        .texto(20, .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text(actividad.avisoAlQuitar + (sePuedePausar ? " " + String(localized: "Si solo quieres parar un tiempo, mejor ponlo en pausa.") : ""))
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    VStack(spacing: 10) {
                        if sePuedePausar { BotonDeVidrio("Mejor pausar", accion: pausar) }
                        BotonDeVidrio("Eliminar", .secundario(texto: Tema.peligro), accion: quitar)
                        BotonDeTexto("Cancelar", color: Tema.tinta) { cerrar() }
                    }
                }
                .foregroundStyle(Tema.tinta)
            }
        }
    }
}
