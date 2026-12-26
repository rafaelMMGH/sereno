import SwiftData
import SwiftUI

/// Crea una actividad o cambia una que ya existe. El teclado espera a que se toque el nombre, para ver primero las opciones.
struct FormularioView: View {
    let hoy: Dia
    private let editada: Actividad?
    /// Avisa qué se agregó y en qué momento quedó.
    private let alAgregar: (_ nombre: String, _ momento: Momento?) -> Void
    private let alQuitar: () -> Void
    private let alPreferirPausa: () -> Void

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var cerrar
    @Environment(\.openURL) private var abrir
    @Query(sort: \Actividad.orden) private var actividades: [Actividad]

    @State private var nombre: String
    /// Sin valor, el que se sugiere por el nombre.
    @State private var iconoElegido: Icono?
    @State private var eligiendoIcono = false
    @State private var vecesAlDia: Int
    /// Sin valor, todo el día.
    @State private var momento: Momento?
    /// Al que se vuelve si deja de ser de varias veces.
    private let momentoDeAntes: Momento
    @State private var idDelAncla: UUID?
    /// Minutos entre marcar el ancla y avisar; 0, sin aviso.
    @State private var espera: Int
    @State private var otraEspera: Bool
    @State private var ritmo: Ritmo
    @State private var dias: Set<DiaDeSemana>
    @State private var porSemana: Int
    @State private var fallo = false
    @State private var quitando = false
    @FocusState private var escribiendo: Bool

    private enum Ritmo: CaseIterable {
        case diario, algunosDias, porSemana, soloHoy

        var nombre: String {
            switch self {
            case .diario: String(localized: "A diario")
            case .algunosDias: String(localized: "Días fijos")
            case .porSemana: String(localized: "Por semana")
            case .soloHoy: String(localized: "Solo hoy")
            }
        }
    }

    init(nuevaEn momento: Momento, hoy: Dia, alAgregar: @escaping (_ nombre: String, _ momento: Momento?) -> Void) {
        self.hoy = hoy
        editada = nil
        self.alAgregar = alAgregar
        alQuitar = {}
        alPreferirPausa = {}
        momentoDeAntes = momento
        _vecesAlDia = State(initialValue: 1)
        _porSemana = State(initialValue: 3)
        _nombre = State(initialValue: "")
        _momento = State(initialValue: momento)
        _espera = State(initialValue: 0)
        _otraEspera = State(initialValue: false)
        _ritmo = State(initialValue: .diario)
        _dias = State(initialValue: [hoy.diaDeSemana])
    }

    init(
        cambiar actividad: Actividad,
        ancla: Actividad?,
        hoy: Dia,
        alQuitar: @escaping () -> Void,
        alPreferirPausa: @escaping () -> Void
    ) {
        self.hoy = hoy
        editada = actividad
        alAgregar = { _, _ in }
        self.alQuitar = alQuitar
        self.alPreferirPausa = alPreferirPausa
        let diario = actividad.dias.count == DiaDeSemana.allCases.count
        momentoDeAntes = actividad.momento
        _vecesAlDia = State(initialValue: actividad.vecesAlDia)
        _porSemana = State(initialValue: actividad.porSemana ?? 3)
        _nombre = State(initialValue: actividad.nombre)
        _iconoElegido = State(initialValue: actividad.iconoElegido)
        _momento = State(initialValue: actividad.todoElDia ? nil : actividad.momento)
        _idDelAncla = State(initialValue: ancla?.id)
        _espera = State(initialValue: actividad.espera ?? 0)
        _otraEspera = State(initialValue: !Self.esperas.contains(actividad.espera ?? 0))
        _ritmo = State(initialValue: !actividad.esHabito ? .soloHoy : actividad.porSemana != nil ? .porSemana : diario ? .diario : .algunosDias)
        _dias = State(initialValue: diario ? [hoy.diaDeSemana] : Set(actividad.dias.compactMap(DiaDeSemana.init)))
    }

    private var frecuencia: Frecuencia {
        switch ritmo {
        case .diario: .diario
        case .algunosDias: .algunosDias(dias)
        case .porSemana: .porSemana(porSemana)
        case .soloHoy: .soloHoy
        }
    }

    private var icono: Icono { iconoElegido ?? .sugerido(para: nombre) }

    private static let esperas = [0, 30, 60, 120]

    private var ancla: Actividad? { actividades.first { $0.id == idDelAncla } }

    private var anclas: [Actividad] {
        actividades.filter { !$0.todoElDia && $0.momento == momento && $0.esHabito && $0.id != editada?.id && ($0.pausa(en: hoy) == nil || $0.id == idDelAncla) }
    }

    private var lista: Bool {
        !nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (ritmo != .algunosDias || !dias.isEmpty)
    }

    private var diasElegidos: Set<DiaDeSemana> { ritmo == .algunosDias ? dias : Set(DiaDeSemana.allCases) }

    /// Si hay algo que se perdería al cerrar.
    private var cambio: Bool {
        guard let editada else { return !nombre.isEmpty || iconoElegido != nil }
        // La de antes puede ya no existir.
        let anclaDeAntes = actividades.first { $0.id == editada.despuesDe }?.id
        let antes = Set(editada.dias.compactMap(DiaDeSemana.init))
        return nombre != editada.nombre || iconoElegido != editada.iconoElegido || (momento ?? .noche) != editada.momento || idDelAncla != anclaDeAntes
            || (momento == nil) != editada.todoElDia || vecesAlDia != editada.vecesAlDia || (ritmo == .porSemana ? porSemana : nil) != editada.porSemana
            || espera != editada.espera ?? 0
            || (editada.esHabito && diasElegidos != antes)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { pagina in
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        campoNombre
                        pregunta("¿Cuántas veces al día?") {
                            Contador(titulo: "¿Cuántas veces al día?", texto: String(localized: "\(vecesAlDia) veces al día"), valor: $vecesAlDia, limites: 1...20)
                        }
                        pregunta("¿En qué momento?") {
                            Selector(titulo: "¿En qué momento?", valor: $momento, opciones: momentos)
                            if momento == nil { nota("Sale en mañana, tarde y noche con la misma cuenta.") }
                        }
                        // Lo de «Solo por hoy» no se repite ni se apoya en nada.
                        if editada?.esHabito != false {
                            if !anclas.isEmpty { campoAncla }
                            if let ancla, ritmo != .soloHoy { campoEspera(ancla) }
                            campoRitmo
                        }
                    }
                    .padding(.horizontal, Tema.margen)
                    .padding(.vertical, 14)
                    .id("todo")
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: ritmo) {
                    // Lo que se abre al elegir quedaría tapado por el botón de abajo. Primero tiene que terminar de abrirse.
                    Task {
                        try? await Task.sleep(for: .milliseconds(280))
                        withAnimation(.smooth(duration: 0.3)) { pagina.scrollTo("todo", anchor: .bottom) }
                    }
                }
            }
            .alPie {
                VStack(spacing: 6) {
                    // Con el teclado abierto no hace falta y quitaría lugar.
                    if editada != nil, !escribiendo {
                        BotonDeTexto("Eliminar actividad", color: Tema.peligro) { quitando = true }
                    }
                    BotonDeVidrio(editada == nil ? "Agregar a mi día" : "Guardar cambios", accion: guardar)
                        .disabled(!lista)
                }
                .sobreLaPagina()
            }
            .foregroundStyle(Tema.tinta)
            .background(Tema.fondo.ignoresSafeArea())
            .navigationTitle(editada == nil ? "Nueva actividad" : "Editar actividad")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $eligiendoIcono) {
                ElegirIconoView(elegido: icono) {
                    iconoElegido = $0
                    eligiendoIcono = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonDeCerrar { cerrar() } }
            }
        }
        // Deslizar hacia abajo no debe perder lo que ya se escribió.
        .interactiveDismissDisabled(cambio)
        .onChange(of: momento) { idDelAncla = nil }
        .onChange(of: vecesAlDia) { if vecesAlDia == 1, momento == nil { momento = momentoDeAntes } }
        .onChange(of: idDelAncla) { if idDelAncla == nil { espera = 0; otraEspera = false } }
        .onChange(of: espera) { if espera > 0 { Task { _ = await PermisoDeAvisos.comun.pedir() } } }
        .onChange(of: ritmo) { if ritmo == .soloHoy { idDelAncla = nil } }
        .sheet(isPresented: $quitando) {
            if let editada {
                QuitarView(actividad: editada, hoy: hoy, quitar: alQuitar, pausar: alPreferirPausa)
            }
        }
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    /// «Todo el día» solo tiene sentido si son varias veces.
    private var momentos: [(Momento?, String)] {
        let suyos: [(Momento?, String)] = Momento.allCases.map { ($0, $0.nombre) }
        return vecesAlDia > 1 || momento == nil ? suyos + [(nil, String(localized: "Todo el día"))] : suyos
    }

    private var campoNombre: some View {
        VStack(alignment: .leading, spacing: 0) {
            etiqueta("¿Qué quieres hacer?")
            HStack(spacing: 12) {
                botonDelIcono
                TextField("Regar las plantas", text: $nombre, prompt: Text("Regar las plantas").foregroundStyle(Tema.apagado))
                    .texto(22, .semibold)
                    .focused($escribiendo)
                    .submitLabel(.done)
                    .tint(Tema.hecho)
                    .frame(minHeight: 56)
                    .accessibilityLabel("¿Qué quieres hacer?")
            }
            .padding(.vertical, 8)
            Rectangle().frame(height: 2)
            Text(iconoElegido == nil ? "Icono sugerido por el nombre. Puedes cambiarlo." : "Este icono lo elegiste tú.")
                .texto(13)
                .foregroundStyle(Tema.secundario)
                .padding(.top, 8)
        }
    }

    private var botonDelIcono: some View {
        Button {
            escribiendo = false
            eligiendoIcono = true
        } label: {
            DibujoDeIcono(icono, 30)
                .frame(minWidth: 52, minHeight: 52)
                .foregroundStyle(Tema.sobreHecho)
                .background(Tema.hecho, in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cambiar el icono")
        .accessibilityValue(icono.nombre)
    }

    private var campoAncla: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                etiqueta("¿Después de qué?")
                if editada == nil {
                    Text("Sin hora: se apoya en algo que ya haces.")
                        .texto(13)
                        .foregroundStyle(Tema.secundario)
                }
            }
            Renglones {
                ForEach(anclas) { a in
                    Opcion(titulo: a.nombre, elegida: a.id == idDelAncla) {
                        withAnimation(.smooth(duration: 0.25)) { idDelAncla = a.id == idDelAncla ? nil : a.id }
                    }
                }
            }
        }
        // Lo de «Solo hoy» va aparte, abajo de los hábitos: ahí no se apoya en nada.
        .disabled(ritmo == .soloHoy)
        .opacity(ritmo == .soloHoy ? 0.35 : 1)
    }

    private func campoEspera(_ ancla: Actividad) -> some View {
        pregunta("¿Te aviso después?") {
            Selector(
                titulo: "¿Te aviso después?",
                valor: Binding { otraEspera ? -1 : espera } set: { elegida in
                    withAnimation(.smooth(duration: 0.25)) {
                        otraEspera = elegida < 0
                        espera = elegida < 0 ? 90 : elegida
                    }
                },
                opciones: Self.esperas.map { ($0, $0 == 0 ? String(localized: "No") : Espera.tiempo($0)) } + [(-1, String(localized: "Otro"))]
            )
            if otraEspera { ruedaDeEspera }
            if espera > 0, PermisoDeAvisos.comun.estado == .no {
                Button { abrir(URL(string: UIApplication.openNotificationSettingsURLString)!) } label: {
                    Text("El iPhone no deja avisar a Sereno. \(Text("Abrir Ajustes").foregroundStyle(Tema.enlace).fontWeight(.semibold))")
                        .texto(13)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Tema.secundario)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            } else {
                Text(
                    espera == 0
                        ? "Sin aviso: solo queda después de \(ancla.nombre) en tu lista."
                        : "Cuando marques \(ancla.nombre), espero \(Espera.tiempo(espera)) y te aviso. Si ya está hecho, no llega nada."
                )
                .texto(13)
                .foregroundStyle(Tema.secundario)
            }
        }
    }

    private var ruedaDeEspera: some View {
        // Nunca queda en cero: para eso está «No».
        HStack(spacing: 0) {
            Picker("Horas", selection: Binding { espera / 60 } set: { espera = max($0 * 60 + espera % 60, 5) }) {
                ForEach(0..<9) { Text("\($0) h").tag($0) }
            }
            Picker("Minutos", selection: Binding { espera % 60 } set: { espera = max(espera / 60 * 60 + $0, 5) }) {
                ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { Text("\($0) min").tag($0) }
            }
        }
        .pickerStyle(.wheel)
        .frame(height: 140)
        .clipped()
    }

    private var campoRitmo: some View {
        pregunta("¿Cada cuánto?") {
            Selector(
                titulo: "¿Cada cuánto?",
                valor: $ritmo.animation(.smooth(duration: 0.25)),
                opciones: (editada == nil ? Ritmo.allCases : [.diario, .algunosDias, .porSemana]).map { ($0, $0.nombre) }
            )
            if ritmo == .algunosDias {
                HStack(spacing: 0) {
                    ForEach(DiaDeSemana.allCases) { d in
                        if d != .lunes { Spacer(minLength: 0) }
                        diaBoton(d)
                    }
                }
                if let proximo { nota("Aparecerá el \(proximo.nombre).") }
            }
            if ritmo == .porSemana {
                Contador(titulo: "¿Cada cuánto?", texto: String(localized: "\(porSemana) veces por semana"), valor: $porSemana, limites: 1...6)
                nota("El día que quieras. Cuando completes las \(porSemana), descansa hasta el lunes.")
            }
        }
    }

    /// El primer día en que se verá, si no es hoy.
    private var proximo: DiaDeSemana? {
        guard !dias.isEmpty, !dias.contains(hoy.diaDeSemana) else { return nil }
        return (1...6).map { hoy.sumando($0).diaDeSemana }.first(where: dias.contains)
    }

    private func diaBoton(_ d: DiaDeSemana) -> some View {
        let elegido = dias.contains(d)
        return Button {
            if elegido { dias.remove(d) } else { dias.insert(d) }
        } label: {
            Text(d.inicial)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 44, height: 44)
                .foregroundStyle(elegido ? Tema.fondo : Tema.tinta)
                .background(elegido ? Tema.tinta : Tema.superficie, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(d.nombre.conMayuscula)
        .accessibilityAddTraits(elegido ? .isSelected : [])
    }

    private func nota(_ texto: LocalizedStringKey) -> some View {
        Text(texto).texto(13).foregroundStyle(Tema.secundario)
    }

    private func etiqueta(_ texto: LocalizedStringKey) -> some View {
        Text(texto)
            .texto(13, .semibold)
            .foregroundStyle(Tema.secundario)
            .accessibilityAddTraits(.isHeader)
    }

    private func pregunta(_ texto: LocalizedStringKey, @ViewBuilder _ contenido: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            etiqueta(texto)
            contenido()
        }
    }

    private func guardar() {
        let diario = Diario(contexto: contexto)
        do {
            if let editada {
                try diario.cambiar(
                    editada, nombre: nombre, icono: iconoElegido, momento: momento,
                    dias: editada.esHabito ? diasElegidos : [], porSemana: ritmo == .porSemana ? porSemana : nil,
                    vecesAlDia: vecesAlDia, despuesDe: ancla, espera: espera > 0 ? espera : nil, hoy: hoy
                )
            } else {
                let nueva = try diario.agregar(
                    nombre, icono: iconoElegido, momento: momento, frecuencia: frecuencia,
                    vecesAlDia: vecesAlDia, despuesDe: ancla, espera: espera > 0 ? espera : nil, hoy: hoy
                )
                alAgregar(nueva.nombre, momento)
            }
            cerrar()
        } catch {
            fallo = true
        }
    }
}

#if DEBUG
#Preview {
    FormularioView(nuevaEn: .manana, hoy: .hoy()) { _, _ in }
        .modelContainer(try! Demostracion.contenedor())
}
#endif
