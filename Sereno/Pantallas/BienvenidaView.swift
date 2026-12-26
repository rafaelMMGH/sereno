import SwiftData
import SwiftUI

/// La primera vez: un saludo, elegir actividades y, si se quiere, los avisos.
/// Desde un momento vacío de Hoy se abre directo en elegir.
struct BienvenidaView: View {
    let hoy: Dia
    /// El momento desde el que se pidió elegir. Sin valor, es la primera vez.
    var desde: Momento?
    /// Dice en qué momento conviene quedarse.
    let alTerminar: (Momento) -> Void

    @Environment(\.modelContext) private var contexto
    /// Los avisos se ofrecen con las primeras actividades; después ya se sabe dónde están.
    private let sonLasPrimeras: Bool
    @State private var ruta: [Paso] = []
    @State private var eleccion: Eleccion
    /// Los momentos que avisarían.
    @State private var prendidos: Set<Momento> = []
    /// Mientras el iPhone pregunta, para no preguntar dos veces.
    @State private var pidiendo = false
    @State private var fallo = false

    private enum Paso { case elegir, avisos }

    init(hoy: Dia, desde: Momento? = nil, yaEstan: [Momento: [String]] = [:], alTerminar: @escaping (Momento) -> Void) {
        self.hoy = hoy
        self.desde = desde
        self.alTerminar = alTerminar
        sonLasPrimeras = yaEstan.isEmpty
        _eleccion = State(initialValue: Eleccion(yaEstan: yaEstan))
    }

    var body: some View {
        NavigationStack(path: $ruta) {
            Group {
                if let desde {
                    elegir.toolbar {
                        ToolbarItem(placement: .cancellationAction) { BotonDeCerrar { alTerminar(desde) } }
                    }
                } else {
                    SaludoView { ruta = [.elegir] }
                        .navigationTitle("Sereno")
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
            .navigationDestination(for: Paso.self) { paso in
                switch paso {
                case .elegir: elegir
                case .avisos: avisos
                }
            }
        }
        .foregroundStyle(Tema.tinta)
        .tint(Tema.tinta)
        // Deslizar hacia abajo no debe perder lo que ya se eligió.
        .interactiveDismissDisabled(eleccion.cuantas > 0)
        .alert("No se pudo guardar", isPresented: $fallo) {} message: {
            Text("Inténtalo de nuevo.")
        }
    }

    private var elegir: some View {
        ElegirView(eleccion: $eleccion) { Task { await seguir() } }
            .conTituloOculto("Elegir actividades")
    }

    private var avisos: some View {
        OfrecerAvisosView(eleccion: eleccion, prendidos: $prendidos, pidiendo: pidiendo) {
            terminar()
        } alAvisar: {
            Task { await avisar() }
        }
        .conTituloOculto("Avisos")
    }

    /// Los avisos solo se ofrecen a quien puede tenerlos y aún no los tiene.
    private func seguir() async {
        guard eleccion.cuantas > 0, sonLasPrimeras else { return terminar() }
        await PermisoDeAvisos.comun.leer()
        guard ruta.last != .avisos else { return }
        if PermisoDeAvisos.comun.estado == .no || !AjustesDeAvisos.guardados.prendidos.isEmpty { return terminar() }
        prendidos = Set(Momento.allCases.filter { !eleccion.completa($0).isEmpty })
        ruta.append(.avisos)
    }

    private func avisar() async {
        guard !pidiendo else { return }
        pidiendo = true
        let puede = await PermisoDeAvisos.comun.pedir()
        pidiendo = false
        // Con o sin permiso, se llega a Hoy: ahí se puede cambiar de opinión.
        terminar(avisando: puede ? prendidos : [])
    }

    private func terminar(avisando: Set<Momento> = []) {
        do {
            if eleccion.cuantas > 0 { try Diario(contexto: contexto).empezar(con: eleccion, hoy: hoy) }
            if !avisando.isEmpty {
                AjustesDeAvisos.guardados.prendidos = avisando
                Agenda.ponerAlDia(contexto)
            }
            alTerminar(eleccion.inicio(desde: desde ?? .actual()))
        } catch {
            contexto.rollback()
            fallo = true
        }
    }
}

private extension View {
    /// El título ya va grande en la pantalla; este queda para el botón de volver y VoiceOver.
    func conTituloOculto(_ titulo: LocalizedStringKey) -> some View {
        navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) } }
            .background(Tema.fondo.ignoresSafeArea())
    }
}

/// El título de un paso, con una línea que lo explica.
private struct Encabezado: View {
    let titulo: LocalizedStringKey
    let texto: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titulo)
                .texto(28, .semibold)
                .accessibilityAddTraits(.isHeader)
            Text(texto)
                .texto(15)
                .foregroundStyle(Tema.secundario)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Saludo

private struct SaludoView: View {
    let seguir: () -> Void

    @Environment(\.accessibilityReduceMotion) private var menosMovimiento
    @Environment(\.dynamicTypeSize) private var letra
    @State private var alto: CGFloat = 0
    @State private var crecidas = false

    /// Siete días: los que se hizo y los que no, sin que falte ninguno.
    private static let barras: [CGFloat] = [56, 170, 56, 230, 56, 286, 330]

    var body: some View {
        // Con la letra muy grande, las barras le dejan lugar.
        let escala = min(max(alto * (letra.isAccessibilitySize ? 0.3 : 0.46), 150), 330) / 330
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Sereno").texto(17, .semibold).frame(minHeight: 44)
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(Self.barras.enumerated()), id: \.offset) { i, altura in
                        if i > 0 { Spacer(minLength: 4) }
                        Capsule()
                            .fill(altura > 56 ? Tema.hecho : Tema.fondoDePila)
                            .frame(width: 38, height: crecidas || menosMovimiento ? max(altura * escala, 38) : 38)
                            .animation(.spring(duration: 0.7, bounce: 0.2).delay(Double(i) * 0.06), value: crecidas)
                            .frame(height: 330 * escala, alignment: .bottom)
                    }
                }
                .padding(.top, 20)
                .accessibilityHidden(true)
                Text("Un ayudante que no\u{A0}hace ruido")
                    .texto(34, .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 40)
                Text("Sin horarios y sin rachas que perder. Marca lo que hiciste y sigue con tu día.")
                    .texto(17)
                    .foregroundStyle(Tema.secundario)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { alto = $0 }
        .alPie { BotonDeVidrio("Elegir mis actividades", accion: seguir) }
        .background(Tema.fondo.ignoresSafeArea())
        // Crecen cuando ya se sabe cuánto lugar tienen.
        .onChange(of: alto) { crecidas = true }
    }
}

// MARK: - Elegir

private struct ElegirView: View {
    @Binding var eleccion: Eleccion
    let seguir: () -> Void

    /// El momento para el que se escribe otra.
    @State private var otraEn: Momento?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Encabezado(titulo: "¿Qué quieres que sea\u{A0}parte\u{A0}de tu día?", texto: "Empieza con pocas. Luego puedes sumar o quitar.")
                ForEach(Momento.allCases) { grupo($0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tema.margen)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .alPie {
            BotonDeVidrio(eleccion.cuantas == 0 ? "Seguir sin elegir" : "Seguir con \(eleccion.cuantas)", accion: seguir)
                // La lista es larga y sus opciones se verían cortadas alrededor del botón.
                .background {
                    LinearGradient(stops: [.init(color: Tema.fondo.opacity(0), location: 0), .init(color: Tema.fondo, location: 0.3)], startPoint: .top, endPoint: .bottom)
                        .padding(.horizontal, -Tema.margen)
                        .padding(.top, -24)
                        .padding(.bottom, -60)
                        .allowsHitTesting(false)
                }
        }
        .sensoryFeedback(.selection, trigger: eleccion)
        .sheet(item: $otraEn) { momento in
            OtraView(momento: momento) { nombre in
                withAnimation(.smooth(duration: 0.25)) { eleccion.escribir(nombre, en: momento) }
            }
        }
    }

    private func grupo(_ momento: Momento) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(momento.nombre)
                .texto(17, .semibold)
                .accessibilityAddTraits(.isHeader)
            Renglones {
                ForEach(eleccion.opciones(momento), id: \.self) { nombre in
                    Opcion(titulo: nombre, icono: .sugerido(para: nombre), elegida: eleccion.incluye(nombre, en: momento)) {
                        withAnimation(.smooth(duration: 0.2)) { eleccion.alternar(nombre, en: momento) }
                    }
                }
                Button { otraEn = momento } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(.system(size: 15, weight: .medium))
                        Text("Otra").texto(15, .medium)
                    }
                    .padding(.horizontal, 15)
                    .frame(minHeight: 44)
                    .overlay { Capsule().strokeBorder(Tema.apagado, lineWidth: 1.5) }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Escribir otra para la \(momento.nombre.conMinuscula)")
            }
        }
    }
}

/// Una actividad que no se ofrecía. El teclado espera a que se toque el campo.
private struct OtraView: View {
    let momento: Momento
    let agregar: (String) -> Void

    @Environment(\.dismiss) private var cerrar
    @State private var nombre = ""
    @State private var alto: CGFloat = 130

    private var vacia: Bool { nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("¿Qué quieres hacer?")
                        .texto(13, .semibold)
                        .foregroundStyle(Tema.secundario)
                        .accessibilityHidden(true)
                    HStack(spacing: 12) {
                        DibujoDeIcono(.sugerido(para: nombre), 30)
                            .frame(minWidth: 52, minHeight: 52)
                            .foregroundStyle(Tema.sobreHecho)
                            .background(Tema.hecho, in: .rect(cornerRadius: 18))
                        TextField("Regar las plantas", text: $nombre, prompt: Text("Regar las plantas").foregroundStyle(Tema.apagado))
                            .texto(22, .semibold)
                            .submitLabel(.done)
                            .onSubmit(guardar)
                            .tint(Tema.hecho)
                            .frame(minHeight: 56)
                            .accessibilityLabel("¿Qué quieres hacer?")
                    }
                    .padding(.vertical, 8)
                    Rectangle().frame(height: 2)
                    Text("El icono sale del nombre. Lo puedes cambiar después.")
                        .texto(13)
                        .foregroundStyle(Tema.secundario)
                        .padding(.top, 8)
                }
                .padding(.horizontal, Tema.margen)
                .padding(.vertical, 12)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { alto = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .alPie { BotonDeVidrio("Agregar", accion: guardar).disabled(vacia) }
            .foregroundStyle(Tema.tinta)
            .background(Tema.fondo.ignoresSafeArea())
            .navigationTitle("Otra para la \(momento.nombre.conMinuscula)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { BotonDeCerrar { cerrar() } }
            }
        }
        // La barra de arriba y el botón de abajo, más lo que haya en medio.
        .presentationDetents([.height(alto + 146)])
        .interactiveDismissDisabled(!vacia)
    }

    private func guardar() {
        guard !vacia else { return }
        agregar(nombre)
        cerrar()
    }
}

// MARK: - Avisos

private struct OfrecerAvisosView: View {
    let eleccion: Eleccion
    @Binding var prendidos: Set<Momento>
    let pidiendo: Bool
    let alSeguir: () -> Void
    let alAvisar: () -> Void

    @Environment(\.dynamicTypeSize) private var letra
    private let ajustes = AjustesDeAvisos.guardados

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Encabezado(
                    titulo: "¿Quieres un aviso por\u{A0}momento?",
                    texto: "Llega sin sonido y solo si te falta algo. Si no lo quieres, todo funciona igual."
                )
                muestra.padding(.top, 28)
                VStack(spacing: 8) {
                    ForEach(Momento.allCases.filter { !eleccion.completa($0).isEmpty }) { fila($0) }
                }
                .padding(.top, 12)
                Text("Podrás cambiar las horas en Avisos.")
                    .texto(13)
                    .foregroundStyle(Tema.secundario)
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tema.margen)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .alPie { botones }
    }

    /// Las dos respuestas valen lo mismo.
    private var botones: some View {
        let orden = letra.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return orden {
            BotonDeVidrio("Ahora no", .secundario(), accion: alSeguir)
            BotonDeVidrio("Avisarme", accion: alAvisar).disabled(prendidos.isEmpty)
        }
        .disabled(pidiendo)
    }

    private func hora(_ momento: Momento) -> String {
        let hora = ajustes.hora(momento)
        return Dia.hoy().fecha(hora: hora.hora, minuto: hora.minuto).formatted(date: .omitted, time: .shortened)
    }

    private var muestra: some View {
        let ultimo = Momento.allCases.last(where: prendidos.contains)
        return MuestraDeAviso(aviso: ultimo.map {
            (PlanDeAvisos.titulo($0), hora($0), PlanDeAvisos.texto(eleccion.completa($0)))
        })
        .background(Tema.panel, in: .rect(cornerRadius: 28))
        .padding(.horizontal, 14)
        .padding(.vertical, 26)
        .background(Tema.fondoDePila, in: .rect(cornerRadius: 36))
    }

    private func fila(_ momento: Momento) -> some View {
        Toggle(isOn: Binding { prendidos.contains(momento) } set: { prender in
            withAnimation(.smooth(duration: 0.25)) {
                if prender { prendidos.insert(momento) } else { prendidos.remove(momento) }
            }
        }) {
            HStack {
                Text(momento.nombre).texto(17, .medium)
                Spacer(minLength: 8)
                Text(hora(momento))
                    .texto(16)
                    .monospacedDigit()
                    .foregroundStyle(Tema.secundario)
            }
        }
        .tint(Tema.hecho)
        .padding(.leading, 18)
        .padding(.trailing, 16)
        .frame(minHeight: 60)
        .background(Tema.superficie, in: .rect(cornerRadius: 28))
    }
}

#if DEBUG
#Preview {
    BienvenidaView(hoy: .hoy()) { _ in }.modelContainer(try! Demostracion.vacio())
}
#endif
