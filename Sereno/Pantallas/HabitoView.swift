import SwiftData
import SwiftUI

/// Busca el hábito cada vez, porque los datos se vuelven a abrir cuando cambian desde un widget.
struct HabitoPorID: View {
    let id: UUID
    let hoy: Dia
    let alQuitar: () -> Void

    @Query private var actividades: [Actividad]

    var body: some View {
        if let actividad = actividades.first(where: { $0.id == id }) {
            HabitoView(actividad: actividad, hoy: hoy, alQuitar: alQuitar)
        } else {
            Tema.fondo.ignoresSafeArea()
        }
    }
}

/// Un hábito por dentro: cuántas veces, en qué etapa va y sus últimas once semanas.
struct HabitoView: View {
    let actividad: Actividad
    let hoy: Dia
    /// Vuelve a la pantalla de antes, porque esta ya no tiene qué mostrar.
    let alQuitar: () -> Void

    @Environment(\.modelContext) private var contexto
    @Query private var actividades: [Actividad]
    @Environment(\.dynamicTypeSize) private var letra
    @State private var fallo = false
    @State private var cambiando = false
    @State private var pausando = false
    @State private var corrigiendo = false
    /// Se eligió «Mejor pausar»: la hoja de pausa espera a que se cierre el formulario.
    @State private var pausarAlCerrar = false
    @Namespace private var espacio

    private enum Accion { case cambiar, pausar, corregir }

    private var ancla: Actividad? { actividades.first { $0.id == actividad.despuesDe } }

    var body: some View {
        // Al quitarlo, esta pantalla aún se está cerrando.
        if actividad.modelContext != nil { contenido }
    }

    private var contenido: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(actividad.nombre)
                    .texto(28, .semibold)
                    .accessibilityAddTraits(.isHeader)
                Text(actividad.descripcion(ancla: ancla))
                    .texto(15)
                    .foregroundStyle(Tema.secundario)
                    .padding(.top, 6)
                etapas
                    .padding(.top, 30)
                if let semana = actividad.textoDeLaSemana(hoy: hoy), actividad.pausa(en: hoy) == nil {
                    estaSemana(semana)
                        .padding(.top, 26)
                }
                Text(actividad.resumenDeVeces)
                    .texto(17, .semibold)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 34)
                    .padding(.bottom, 14)
                cuadricula
                BotonDeVidrio("Corregir días", .secundario(), icono: "calendar") { corrigiendo = true }
                    .origen(Accion.corregir, en: espacio)
                    .padding(.top, 24)
                if let pausa = actividad.pausa(en: hoy) {
                    enPausa(pausa)
                        .padding(.top, 30)
                } else if let dia = actividad.descansoSugerido(hoy: hoy) {
                    sugerencia(dia)
                        .padding(.top, 30)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tema.margen)
            .padding(.vertical, 10)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Tema.tinta)
        .background(Tema.fondo.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if actividad.pausa(en: hoy) == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Pausar", systemImage: "pause.fill") { pausando = true }
                }
                .origen(Accion.pausar, en: espacio)
            }
            SeparadorDeBarra()
            ToolbarItem(placement: .topBarTrailing) {
                Button { cambiando = true } label: { Text("Editar").font(.system(size: 15, weight: .medium)) }
            }
            .origen(Accion.cambiar, en: espacio)
        }
        .sheet(isPresented: $cambiando) {
            if pausarAlCerrar { pausando = true }
            pausarAlCerrar = false
        } content: {
            FormularioView(cambiar: actividad, ancla: ancla, hoy: hoy, alQuitar: quitar) {
                pausarAlCerrar = true
                cambiando = false
            }
            .nace(de: Accion.cambiar, en: espacio)
        }
        .sheet(isPresented: $pausando) {
            PausarView(actividad: actividad, hoy: hoy)
                .nace(de: Accion.pausar, en: espacio)
        }
        .sheet(isPresented: $corrigiendo) {
            CorregirHabitoView(actividad: actividad, hoy: hoy)
                .nace(de: Accion.corregir, en: espacio)
        }
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    /// «2 de 3 esta semana»
    private func estaSemana(_ texto: (titulo: String, detalle: String)) -> some View {
        let van = actividad.hechas(enLaSemanaDe: hoy)
        return HStack(spacing: 16) {
            Text(verbatim: "\(van)")
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 52, height: 52)
                .overlay { Anillo(parte: min(Double(van) / Double(actividad.porSemana ?? 1), 1), grueso: 6) }
            VStack(alignment: .leading, spacing: 2) {
                Text(texto.titulo).texto(16, .semibold)
                Text(texto.detalle).texto(15).foregroundStyle(Tema.secundario)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Tema.superficie, in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texto.titulo)
        .accessibilityValue(texto.detalle)
    }

    private func enPausa(_ pausa: Pausa) -> some View {
        let texto = actividad.textoDePausa(pausa, hoy: hoy)
        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(texto.titulo).texto(15, .semibold)
                Text(texto.detalle).texto(15).foregroundStyle(Tema.secundario)
            }
            .accessibilityElement(children: .combine)
            BotonDeVidrio("Retomar ya") {
                do {
                    try withAnimation { try Diario(contexto: contexto).retomar(actividad, hoy: hoy) }
                } catch { fallo = true }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(Tema.superficie, in: .rect(cornerRadius: 26))
    }

    private func quitar() {
        do {
            try Diario(contexto: contexto).quitar(actividad)
            cambiando = false
            alQuitar()
        } catch { fallo = true }
    }

    private var etapas: some View {
        let actual = actividad.etapa
        // Con letra muy grande solo cabe el nombre de la etapa en la que va.
        let soloActual = letra.isAccessibilitySize
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(Etapa.allCases) { etapa in
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule()
                            .fill(etapa.rawValue <= actual.rawValue ? Tema.tinta : Tema.vacio)
                            .frame(height: 8)
                        if !soloActual { nombre(etapa, actual: actual) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if soloActual { nombre(actual, actual: actual) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Etapa")
        .accessibilityValue(actual.nombre)
    }

    private func nombre(_ etapa: Etapa, actual: Etapa) -> some View {
        Text(etapa.nombre)
            .texto(12, etapa == actual ? .bold : .medium)
            .foregroundStyle(etapa == actual ? Tema.tinta : Tema.secundario)
    }

    private var cuadricula: some View {
        let semanas = actividad.cuadricula(hoy: hoy)
        let cuentas = actividad.porSemana == nil ? [] : Actividad.porSemana(semanas)
        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(DiaDeSemana.allCases) { dia in
                    Text(dia.inicial)
                        .font(.system(size: 12))
                        .foregroundStyle(Tema.secundario)
                        .frame(width: 16, height: 22, alignment: .leading)
                }
            }
            ForEach(Array(semanas.enumerated()), id: \.offset) { i, semana in
                Spacer(minLength: 0)
                VStack(spacing: 5) {
                    ForEach(Array(semana.enumerated()), id: \.offset) { _, cuadro in
                        CuadroDeDia(cuadro: cuadro).frame(width: 22, height: 22)
                    }
                    if let meta = actividad.porSemana { cumplida(cuentas[i], meta) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Últimas once semanas")
        .accessibilityValue("\(semanas.joined().count { $0 == .hecho }) veces")
    }

    /// Al pie de cada semana: ✓ si se cumplió o cuántas van.
    private func cumplida(_ van: Int?, _ meta: Int) -> some View {
        Group {
            if let van, van >= meta {
                Image(systemName: "checkmark").foregroundStyle(Tema.enlace)
            } else if let van {
                Text(verbatim: "\(van)/\(meta)").foregroundStyle(Tema.secundario)
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .fixedSize()
        .frame(width: 22, height: 18)
    }

    private func sugerencia(_ dia: DiaDeSemana) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Los \(dia.plural) no sueles hacerlo. ¿Dejamos ese día como descanso?")
                .texto(15)
            Renglones(espacio: 0) {
                accion("Descansar \(dia.plural)", .bold, Tema.tinta) {
                    try Diario(contexto: contexto).descansar(dia, de: actividad)
                }
                .padding(.trailing, 24)
                accion("Dejar igual", .medium, Tema.secundario) {
                    try Diario(contexto: contexto).noDescansar(dia, de: actividad)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .background(Tema.superficie, in: .rect(cornerRadius: 26))
    }

    private func accion(_ titulo: LocalizedStringKey, _ peso: Font.Weight, _ color: Color, _ hacer: @escaping () throws -> Void) -> some View {
        Button {
            do { try withAnimation { try hacer() } } catch { fallo = true }
        } label: {
            Text(titulo)
                .texto(15, peso)
                .foregroundStyle(color)
                .frame(minHeight: 48)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
