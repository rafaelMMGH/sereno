import SwiftUI

/// Un mes de lunes a domingo, con flechas para ir a los anteriores. Cada quien pinta sus días.
struct CalendarioDelMes<Celda: View>: View {
    /// Cualquier día del mes que se ve.
    @Binding var mes: Dia
    /// El último mes al que se llega.
    let hasta: Dia
    /// Tocar el nombre del mes, si sirve de algo.
    var alTitulo: (() -> Void)?
    @ViewBuilder let celda: (Dia) -> Celda

    var body: some View {
        let dias = mes.suMes
        VStack(spacing: 12) {
            HStack {
                flecha("chevron.backward", "Mes anterior", -1)
                Spacer(minLength: 8)
                if let alTitulo {
                    Button(action: alTitulo) { titulo.frame(minHeight: 44).contentShape(.rect) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Oculta el mes")
                } else {
                    titulo
                }
                Spacer(minLength: 8)
                flecha("chevron.forward", "Mes siguiente", 1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 8) {
                ForEach(DiaDeSemana.allCases) { inicialDelDia($0) }
                ForEach(0..<dias[0].diaDeSemana.rawValue, id: \.self) { _ in Color.clear.frame(height: 1).accessibilityHidden(true) }
                ForEach(dias, id: \.self) { celda($0) }
            }
        }
    }

    private var titulo: some View {
        Text(mes.mesYAnio)
            .texto(17, .semibold)
            .accessibilityAddTraits(.isHeader)
    }

    private func flecha(_ icono: String, _ nombre: LocalizedStringKey, _ paso: Int) -> some View {
        let sePuede = paso < 0 || mes.primeroDelMes(sumando: 1) <= hasta
        return Button { mes = mes.primeroDelMes(sumando: paso) } label: {
            Image(systemName: icono).font(.system(size: 16, weight: .semibold)).frame(width: 44, height: 44).control()
        }
        .buttonStyle(.plain)
        .disabled(!sePuede)
        .opacity(sePuede ? 1 : 0.35)
        .accessibilityLabel(nombre)
    }
}

/// «L», encima de su columna.
func inicialDelDia(_ dia: DiaDeSemana) -> some View {
    Text(dia.inicial)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(Tema.secundario)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
}
