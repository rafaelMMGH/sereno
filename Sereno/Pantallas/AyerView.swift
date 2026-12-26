import SwiftData
import SwiftUI

/// Para marcar lo que se pasó ayer o cualquier día anterior.
struct AyerView: View {
    /// El último que se puede elegir.
    let ayer: Dia

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Query private var actividades: [Actividad]
    @State private var dia: Dia
    @State private var mes: Dia
    @State private var conMes = false
    @State private var fallo = false

    init(ayer: Dia) {
        self.ayer = ayer
        _dia = State(initialValue: ayer)
        _mes = State(initialValue: ayer.primeroDelMes())
    }

    private var hoy: Dia { ayer.sumando(1) }

    private var titulo: String {
        if dia == ayer { return String(localized: "Ayer, \(dia.corto)") }
        return (dia > ayer.sumando(-30) ? dia.corto : dia.largo).conMayuscula
    }

    var body: some View {
        let registros = actividades.filter(\.esHabito).map { Registro($0, hoy: hoy) }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(titulo)
                        .texto(28, .semibold)
                        .accessibilityAddTraits(.isHeader)
                    Text("¿Se te pasó marcar algo? Tócalo.")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                }
                dias(registros)
                ForEach(Lista.delDia(actividades, dia), id: \.titulo) { grupo($0.titulo, $0.actividades) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tema.margen)
            .padding(.top, 32)
            .padding(.bottom, 10)
        }
        .scrollBounceBehavior(.basedOnSize)
        .alPie { BotonDeVidrio("Listo") { cerrar() }.sobreLaPagina() }
        .foregroundStyle(Tema.tinta)
        .background(Tema.fondo.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    // MARK: - Qué día

    @ViewBuilder
    private func dias(_ registros: [Registro]) -> some View {
        if conMes {
            CalendarioDelMes(mes: $mes, hasta: ayer, alTitulo: plegar) { celda($0, registros) }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Button(action: plegar) {
                    HStack(spacing: 8) {
                        Text(dia.mesYAnio).texto(16, .semibold)
                        Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Tema.enlace)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Muestra todo el mes")
                HStack(spacing: 0) {
                    ForEach(tira, id: \.self) { dia in
                        VStack(spacing: 8) {
                            inicialDelDia(dia.diaDeSemana)
                            celda(dia, registros)
                        }
                    }
                }
            }
        }
    }

    /// Siete días con el elegido a la vista: los últimos o, si es de antes, los de alrededor.
    private var tira: [Dia] { min(dia > ayer.sumando(-7) ? ayer : dia.sumando(3), ayer).ultimosSiete }

    private func plegar() {
        mes = dia.primeroDelMes()
        withAnimation(.smooth(duration: 0.3)) { conMes.toggle() }
    }

    /// El anillo dice qué tanto se hizo ese día.
    private func celda(_ otro: Dia, _ registros: [Registro]) -> some View {
        let futuro = otro > ayer, elegido = otro == dia
        let n = otro.numeroDeDia
        let cuenta = futuro ? Cuenta() : registros.reduce(Cuenta()) { $0 + $1.cuenta(n...n, hoy: hoy.numeroDeDia, conLoQueFaltaHoy: true) }
        return Button { dia = otro } label: {
            Text(verbatim: "\(otro.numero)")
                .font(.system(size: 17, weight: futuro ? .regular : .semibold))
                .foregroundStyle(elegido ? Tema.fondo : futuro ? Tema.apagado : Tema.tinta)
                .frame(width: 42, height: 42)
                .background { if elegido { Circle().fill(Tema.tinta) } }
                .overlay { if !futuro, !elegido { Anillo(parte: cuenta.parte ?? 0, grueso: 3) } }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(futuro)
        .sensoryFeedback(.selection, trigger: elegido) { !$0 && $1 }
        .accessibilityLabel(otro.largo)
        .accessibilityValue(futuro ? "" : cuenta.texto)
        .accessibilityAddTraits(elegido ? .isSelected : [])
    }

    // MARK: - Lo de ese día

    private func grupo(_ titulo: String, _ lista: [Actividad]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(titulo)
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
        let hecha = actividad.hecha(dia), cuenta = actividad.cuenta(dia), meta = actividad.meta(dia)
        return Button {
            do { try Diario(contexto: contexto).alternar(actividad, en: dia) } catch { fallo = true }
        } label: {
            HStack(spacing: 6) {
                Text(actividad.nombre).texto(15, .medium)
                if hecha {
                    Check(15)
                } else if meta > 1 {
                    Text(verbatim: "\(cuenta)/\(meta)").texto(13, .semibold).foregroundStyle(Tema.secundario)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .foregroundStyle(hecha ? Tema.sobreHecho : Tema.tinta)
            .background(hecha ? Tema.hecho : Tema.superficie, in: .capsule)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: cuenta)
        .accessibilityValue(meta > 1 && !hecha ? String(localized: "\(cuenta) de \(meta)") : "")
        .accessibilityAddTraits(hecha ? .isSelected : [])
    }
}

#if DEBUG
#Preview {
    AyerView(ayer: .hoy().sumando(-1))
        .modelContainer(try! Demostracion.contenedor())
}
#endif
