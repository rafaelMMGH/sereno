import SwiftData
import SwiftUI

/// Un aviso por momento, a la hora que se elija. O ninguno.
struct AvisosView: View {
    let hoy: Dia

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Environment(\.openURL) private var abrir
    @Environment(\.dynamicTypeSize) private var letra
    @Environment(\.scenePhase) private var fase
    @Query private var actividades: [Actividad]

    @State private var ajustes = AjustesDeAvisos.guardados
    /// El aviso cuya hora se está cambiando.
    @State private var abierto: Cual?
    /// El último que se prendió, para enseñar cómo se verá.
    @State private var ultimo: Cual?
    @State private var alto: CGFloat = 0

    private enum Cual: Hashable {
        case momento(Momento), resumen
    }

    private var permiso: PermisoDeAvisos { .comun }
    private var negado: Bool { permiso.estado == .no }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Uno por momento, a la hora que elijas y sin sonido. O ninguno.")
                        .texto(15)
                        .foregroundStyle(Tema.secundario)
                        .padding(.bottom, 16)
                    if negado { sinPermiso.padding(.bottom, 16) }
                    VStack(spacing: 8) {
                        ForEach(Momento.allCases) { fila($0) }
                        soloSiFalta.padding(.vertical, 6)
                        filaDelResumen
                    }
                    .disabled(negado)
                    .opacity(negado ? 0.45 : 1)
                    Spacer(minLength: 28)
                    muestra
                }
                .padding(.horizontal, Tema.margen)
                .padding(.top, 14)
                .padding(.bottom, 12)
                .frame(minHeight: alto, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { alto = $0 }
            .foregroundStyle(Tema.tinta)
            .background(Tema.fondo.ignoresSafeArea())
            .navigationTitle("Avisos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonDeCerrar { cerrar() } }
            }
        }
        .task { await permiso.leer() }
        .onChange(of: fase) {
            // Un aviso pudo pedir silencio mientras esta hoja estaba abierta.
            if fase == .active { ajustes = .guardados }
        }
        .onChange(of: ajustes) {
            AjustesDeAvisos.guardados = ajustes
            Agenda.ponerAlDia(contexto)
        }
    }

    private var sinPermiso: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("El iPhone no deja avisar a Sereno")
                .texto(17, .semibold)
                .accessibilityAddTraits(.isHeader)
            Text(ajustes.prendidos.isEmpty && !ajustes.resumen.prendido ? "Puedes permitirlo en Ajustes cuando quieras." : "Tus horas siguen guardadas. Puedes permitirlo en Ajustes.")
                .texto(15)
            Button { abrir(URL(string: UIApplication.openNotificationSettingsURLString)!) } label: {
                Text("Abrir Ajustes")
                    .texto(16, .semibold)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(Tema.tinta)
                    .background(Tema.fondo, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Tema.fondo)
        .background(Tema.tinta, in: .rect(cornerRadius: 28))
    }

    // MARK: - Un momento

    private func fila(_ momento: Momento) -> some View {
        let prendido = ajustes.prendidos.contains(momento)
        return VStack(spacing: 0) {
            HStack {
                Text(momento.nombre).texto(17, .medium).accessibilityHidden(true)
                Spacer(minLength: 8)
                if prendido, !letra.isAccessibilitySize { hora(.momento(momento)) }
                Toggle("Aviso de la \(momento.nombre.conMinuscula)", isOn: Binding { prendido } set: { cambiar(momento, $0) })
                    .labelsHidden()
                    .tint(Tema.hecho)
            }
            .frame(minHeight: 60)
            if prendido, letra.isAccessibilitySize {
                hora(.momento(momento)).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
            }
            if prendido, abierto == .momento(momento) {
                RuedaDeHora(fecha: fecha(.momento(momento)))
                    .frame(height: 150)
                    .clipped()
                    .padding(.bottom, 10)
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 16)
        .background(Tema.superficie, in: .rect(cornerRadius: 28))
        .clipShape(.rect(cornerRadius: 28))
    }

    /// Viene apagado: el resumen siempre está a la mano en Ritmo.
    private var filaDelResumen: some View {
        let prendido = ajustes.resumen.prendido
        return VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: Binding { prendido } set: { cambiarResumen($0) }) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Resumen de la semana").texto(17, .medium)
                    Text("Si no marcaste nada, no llega.").texto(13).foregroundStyle(Tema.secundario)
                }
                .padding(.vertical, 8)
            }
            .tint(Tema.hecho)
            .frame(minHeight: 66)
            if prendido {
                Renglones {
                    dia
                    hora(.resumen)
                }
                .padding(.leading, -4)
                .padding(.bottom, 12)
                if abierto == .resumen {
                    RuedaDeHora(fecha: fecha(.resumen))
                        .frame(height: 150)
                        .clipped()
                        .padding(.bottom, 10)
                }
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 16)
        .background(Tema.superficie, in: .rect(cornerRadius: 28))
        .clipShape(.rect(cornerRadius: 28))
    }

    private var dia: some View {
        Menu {
            Picker("Día del resumen", selection: $ajustes.resumen.dia) {
                ForEach(DiaDeSemana.allCases) { Text($0.nombre.conMayuscula).tag($0) }
            }
        } label: {
            Text(ajustes.resumen.dia.nombre.conMayuscula)
                .texto(16, .semibold)
                .foregroundStyle(Tema.tinta)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Tema.fondo, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Día del resumen")
        .accessibilityValue(ajustes.resumen.dia.nombre)
    }

    private func cambiarResumen(_ prender: Bool) {
        guard prender else {
            withAnimation(.smooth(duration: 0.3)) {
                ajustes.resumen.prendido = false
                if abierto == .resumen { abierto = nil }
            }
            return
        }
        Task {
            guard await permiso.pedir() else { return }
            withAnimation(.smooth(duration: 0.3)) {
                ajustes.resumen.prendido = true
                ajustes.silenciado = nil
                abierto = nil
                ultimo = .resumen
            }
        }
    }

    private func hora(_ momento: Cual) -> some View {
        let texto = fecha(momento).wrappedValue.formatted(date: .omitted, time: .shortened)
        return Button { withAnimation(.smooth(duration: 0.3)) { abierto = abierto == momento ? nil : momento } } label: {
            Text(texto)
                .texto(16, .semibold)
                .monospacedDigit()
                .foregroundStyle(abierto == momento ? Tema.enlace : Tema.tinta)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Tema.fondo, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nombreDeLaHora(momento))
        .accessibilityValue(texto)
    }

    private func nombreDeLaHora(_ cual: Cual) -> LocalizedStringKey {
        switch cual {
        case .momento(let momento): "Hora del aviso de la \(momento.nombre.conMinuscula)"
        case .resumen: "Hora del resumen"
        }
    }

    private func fecha(_ cual: Cual) -> Binding<Date> {
        Binding {
            let hora = switch cual {
            case .momento(let momento): ajustes.hora(momento)
            case .resumen: ajustes.resumen.hora
            }
            return hoy.fecha(hora: hora.hora, minuto: hora.minuto)
        } set: {
            let partes = Calendar.sereno.dateComponents([.hour, .minute], from: $0)
            let hora = AjustesDeAvisos.Hora(hora: partes.hour!, minuto: partes.minute!)
            switch cual {
            case .momento(let momento): ajustes.horas[momento] = hora
            case .resumen: ajustes.resumen.hora = hora
            }
        }
    }

    private func cambiar(_ momento: Momento, _ prender: Bool) {
        guard prender else {
            withAnimation(.smooth(duration: 0.3)) {
                ajustes.prendidos.remove(momento)
                if abierto == .momento(momento) { abierto = nil }
            }
            return
        }
        Task {
            guard await permiso.pedir() else { return }
            withAnimation(.smooth(duration: 0.3)) {
                ajustes.prendidos.insert(momento)
                // Si hoy se habían callado, prender uno los trae de vuelta.
                ajustes.silenciado = nil
                abierto = .momento(momento)
                ultimo = abierto
            }
        }
    }

    private var soloSiFalta: some View {
        Toggle(isOn: $ajustes.soloSiFalta) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Solo si falta algo").texto(17, .medium)
                Text("Si ya hiciste todo, no llega nada.").texto(13).foregroundStyle(Tema.secundario)
            }
        }
        .tint(Tema.hecho)
        .padding(.leading, 18)
        .padding(.trailing, 16)
    }

    // MARK: - Así se verá

    /// El que se está cambiando o, si no, el último que se prendió.
    private var ejemplo: Cual? {
        guard !negado else { return nil }
        if let abierto { return abierto }
        let prendidos = Momento.allCases.filter(ajustes.prendidos.contains).map(Cual.momento) + (ajustes.resumen.prendido ? [.resumen] : [])
        return prendidos.first { $0 == ultimo } ?? prendidos.last
    }

    private var muestra: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Así se verá")
                .texto(13, .semibold)
                .foregroundStyle(Tema.secundario)
                .accessibilityAddTraits(.isHeader)
            MuestraDeAviso(aviso: ejemplo.map {
                let hora = fecha($0).wrappedValue.formatted(date: .omitted, time: .shortened)
                return switch $0 {
                case .momento(let momento): (PlanDeAvisos.titulo(momento), hora, texto(momento))
                case .resumen: (Semana.titulo, hora, textoDelResumen)
                }
            })
            .background(Tema.superficie, in: .rect(cornerRadius: 28))
        }
    }

    /// Con la semana pasada o, si aún no hay, con lo que va de esta.
    private var textoDelResumen: String {
        let semanas = [hoy.lunes.sumando(-7), hoy.lunes].lazy.map { Semana(actividades, lunes: $0, hoy: hoy) }
        return semanas.first { $0.cuenta.hechas > 0 }?.textoDelAviso
            ?? String(localized: "Aún no hay nada marcado, así que no llegaría.")
    }

    /// Lo que falta hoy o, si ya no falta nada, como se vería al empezar el día.
    private func texto(_ momento: Momento) -> String {
        let todas = Lista(actividades, momento: momento, dia: hoy).todas
        guard !todas.isEmpty else { return String(localized: "Hoy no hay nada en este momento, así que no llegaría.") }
        let faltan = todas.filter { !$0.hecha(hoy) }
        return PlanDeAvisos.texto((faltan.isEmpty ? todas : faltan).map(\.nombre))
    }
}

/// La rueda del iPhone, de cinco en cinco minutos. La de SwiftUI solo va de uno en uno.
private struct RuedaDeHora: UIViewRepresentable {
    @Binding var fecha: Date

    func makeUIView(context: Context) -> UIDatePicker {
        let rueda = UIDatePicker()
        rueda.datePickerMode = .time
        rueda.preferredDatePickerStyle = .wheels
        rueda.minuteInterval = 5
        rueda.calendar = .sereno
        rueda.timeZone = Calendar.sereno.timeZone
        rueda.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        rueda.addAction(UIAction { [coordinador = context.coordinator] in
            guard let rueda = $0.sender as? UIDatePicker else { return }
            coordinador.alCambiar(rueda.date)
        }, for: .valueChanged)
        return rueda
    }

    func updateUIView(_ rueda: UIDatePicker, context: Context) {
        context.coordinator.alCambiar = { fecha = $0 }
        if rueda.date != fecha { rueda.date = fecha }
    }

    func makeCoordinator() -> Coordinador { Coordinador() }

    @MainActor final class Coordinador {
        var alCambiar: (Date) -> Void = { _ in }
    }
}

/// Un aviso como llegaría. Sin valor, dice que no llegará ninguno.
struct MuestraDeAviso: View {
    let aviso: (titulo: String, hora: String, texto: String)?

    var body: some View {
        HStack(spacing: 12) {
            if let aviso {
                Logo()
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(aviso.titulo).texto(15, .semibold)
                        Spacer(minLength: 8)
                        Text(aviso.hora).texto(13).foregroundStyle(Tema.secundario)
                    }
                    Text(aviso.texto).texto(15).lineLimit(4)
                }
            } else {
                Text("Sin avisos. Tus widgets siguen al día.")
                    .texto(15)
                    .foregroundStyle(Tema.secundario)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// El icono de la app, como sale en un aviso. Se dibuja en `Diseno/icono.html`.
private struct Logo: View {
    var body: some View {
        Image(.logo)
            .resizable()
            .frame(width: 40, height: 40)
            .clipShape(.rect(cornerRadius: 10))
            // En claro, el icono es casi del color de la tarjeta.
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Tema.tinta.opacity(0.08), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    AvisosView(hoy: .hoy()).modelContainer(try! Demostracion.contenedor())
}
#endif
