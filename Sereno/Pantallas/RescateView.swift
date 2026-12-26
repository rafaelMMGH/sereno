import SwiftUI

/// Los datos no se pudieron abrir. No se borra nada: se vuelve a intentar o se usa la última copia.
struct RescateView: View {
    let almacen: Almacen

    @State private var confirmando = false
    @State private var siguieIgual = false

    var body: some View {
        let copia = almacen.ultimaCopia
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Image("objeto-libro")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 96, height: 96)
                    .padding(.top, 72)
                    .padding(.bottom, 12)
                    .accessibilityHidden(true)
                Text("No pude abrir tus actividades")
                    .texto(28, .semibold)
                    .accessibilityAddTraits(.isHeader)
                Text("No se borró nada de tu iPhone. Inténtalo de nuevo; si no funciona, reinicia el iPhone y vuelve a abrir la app.")
                    .texto(17)
                    .foregroundStyle(Tema.secundario)
                if let copia {
                    Text("También hay una copia del \(copia.dia.diaYMes).")
                        .texto(17)
                        .foregroundStyle(Tema.secundario)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .alPie {
            VStack(spacing: 10) {
                BotonDeVidrio("Intentar de nuevo") { siguieIgual = !almacen.reintentar() }
                if copia != nil { BotonDeVidrio("Usar la copia", .secundario()) { confirmando = true } }
            }
        }
        .foregroundStyle(Tema.tinta)
        .background(Tema.fondo.ignoresSafeArea())
        .alert("Todavía no se puede", isPresented: $siguieIgual) {} message: {
            Text("No se borró nada.")
        }
        .alert("¿Usar la copia?", isPresented: $confirmando, presenting: copia) { copia in
            Button("Usar la copia") { siguieIgual = !almacen.usar(copia) }
            Button("Cancelar", role: .cancel) {}
        } message: { copia in
            Text("Volverás a como estaba todo el \(copia.dia.diaYMes). Lo que marcaste después no aparecerá.")
        }
    }
}
