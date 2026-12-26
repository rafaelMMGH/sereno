import SwiftData
import SwiftUI

/// El día terminado, solo para mirar.
struct ResumenDelDiaView: View {
    let dia: Dia

    @Environment(\.dismiss) private var cerrar
    @Query private var actividades: [Actividad]

    var body: some View {
        let listas = Momento.allCases.map { ($0, Lista(actividades, momento: $0, dia: dia).todas) }
        let todas = listas.flatMap(\.1)
        let hechas = todas.count { $0.hecha(dia) }

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Resumen del día")
                        .texto(28, .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text("Hiciste \(hechas) de \(todas.count) \(todas.count == 1 ? "cosa" : "cosas").")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                }
                ForEach(listas.filter { !$0.1.isEmpty }, id: \.0) { momento, lista in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(momento.nombre)
                            .texto(13, .semibold)
                            .foregroundStyle(Tema.secundario)
                            .accessibilityAddTraits(.isHeader)
                        Renglones {
                            ForEach(lista) { ficha($0) }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tema.margen)
            .padding(.top, 32)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .alPie {
            VStack(alignment: .leading, spacing: 18) {
                if hechas < todas.count {
                    Text("Lo que faltó no se acumula. Mañana la lista empieza limpia.")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                }
                BotonDeVidrio("Buenas noches") { cerrar() }
            }
        }
        .foregroundStyle(Tema.tinta)
        .background(Tema.fondo.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }

    private func ficha(_ actividad: Actividad) -> some View {
        let hecha = actividad.hecha(dia)
        return Text(actividad.nombre)
            .texto(15, .medium)
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .foregroundStyle(hecha ? Tema.sobreHecho : Tema.secundario)
            .background {
                if hecha {
                    Capsule().fill(Tema.hecho)
                } else {
                    Capsule().strokeBorder(Tema.apagado, lineWidth: 1.5)
                }
            }
            .accessibilityValue(hecha ? "Hecha" : "Sin marcar")
    }
}

#if DEBUG
#Preview {
    ResumenDelDiaView(dia: .hoy()).modelContainer(try! Demostracion.contenedor())
}
#endif
