import SwiftUI

/// Todos los iconos, por temas.
struct ElegirIconoView: View {
    let elegido: Icono
    let elegir: (Icono) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(Icono.Grupo.allCases) { grupo in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(grupo.nombre)
                            .texto(13, .semibold)
                            .foregroundStyle(Tema.secundario)
                            .accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 4)], spacing: 4) {
                            ForEach(grupo.iconos) { boton($0) }
                        }
                    }
                }
            }
            .padding(.horizontal, Tema.margen)
            .padding(.vertical, 14)
        }
        .foregroundStyle(Tema.tinta)
        .background(Tema.fondo.ignoresSafeArea())
        .navigationTitle("Elige un icono")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func boton(_ icono: Icono) -> some View {
        Button { elegir(icono) } label: {
            DibujoDeIcono(icono, 26)
                .frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(icono == elegido ? Tema.fondo : Tema.tinta)
                .background(icono == elegido ? Tema.tinta : .clear, in: .rect(cornerRadius: 16))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icono.nombre)
        .accessibilityAddTraits(icono == elegido ? .isSelected : [])
    }
}
