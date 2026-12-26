import Combine
import SwiftData
import SwiftUI

enum Ruta: Hashable {
    case habito(UUID)
}

enum Pestana: Int, CaseIterable {
    case hoy, ritmo

    var nombre: String { self == .hoy ? String(localized: "Hoy") : String(localized: "Ritmo") }
    var icono: String { self == .hoy ? "checkmark.circle.fill" : "chart.bar.fill" }
}

/// Lo que se abre encima de todo.
enum Encima: Identifiable, Hashable {
    case nueva, elegir, ayer, resumen, avisos, datos
    /// El resumen de la semana que empieza ese lunes.
    case semana(Dia)

    var id: Self { self }
}

/// Lo que sostiene la app: Hoy, Ritmo y lo que se abre desde ellas.
struct PrincipalView: View {
    @Environment(\.scenePhase) private var fase
    @Environment(\.colorScheme) private var tema
    @Query private var actividades: [Actividad]

    @State private var hoy = Dia.hoy()
    @State private var momento: Momento
    /// El último momento que puso el reloj, para no mover la pantalla si no ha cambiado.
    @State private var momentoDelReloj = Momento.actual()
    @State private var pestana = Pestana.hoy
    // Cada pestaña recuerda dónde se quedó.
    @State private var rutaDeHoy: [Ruta] = []
    @State private var rutaDeRitmo: [Ruta] = []
    @State private var encima: Encima?
    /// Lo que ocupa abajo la barra de pestañas de antes de iOS 26.
    @State private var altoDeLaBarra: CGFloat = 0
    @State private var aviso: String?
    @Namespace private var espacio

    init(momento: Momento = .actual()) {
        _momento = State(initialValue: momento)
        #if DEBUG
        _pestana = State(initialValue: Demostracion.enRitmo ? .ritmo : .hoy)
        _encima = State(initialValue: Demostracion.encima)
        #endif
    }

    var body: some View {
        TabView(selection: $pestana) {
            NavigationStack(path: $rutaDeHoy) {
                HoyView(hoy: hoy, momento: $momento, ruta: $rutaDeHoy, aviso: aviso, espacio: espacio) { encima = $0 }
                    .background(Tema.fondo.ignoresSafeArea())
                    // En Hoy manda el momento: la noche es oscura aunque el tema sea claro.
                    .environment(\.colorScheme, paisaje.oscuro ? .dark : .light)
                    .environment(\.sobreLaNoche, momento == .noche)
                    .toolbarColorScheme(paisaje.oscuro ? .dark : .light, for: .navigationBar)
                    .onGeometryChange(for: CGFloat.self, of: \.safeAreaInsets.bottom) { altoDeLaBarra = $0 }
                    .navigationTitle("Hoy")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { barraDeHoy }
                    .navigationDestination(for: Ruta.self) { destino($0) { rutaDeHoy = [] }.sobreLasPestanas() }
                    .sobreLasPestanas()
            }
            .tabItem { Label(Pestana.hoy.nombre, systemImage: Pestana.hoy.icono) }
            .tag(Pestana.hoy)

            NavigationStack(path: $rutaDeRitmo) {
                RitmoView(hoy: hoy, ruta: $rutaDeRitmo, espacio: espacio) { encima = $0 }
                    .background(Tema.cabecera.ignoresSafeArea())
                    .navigationTitle("Ritmo")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { tituloAlInicio(.ritmo, Tema.tinta) }
                    .navigationDestination(for: Ruta.self) { destino($0) { rutaDeRitmo = [] }.sobreLasPestanas() }
                    .sobreLasPestanas()
            }
            .tabItem { Label(Pestana.ritmo.nombre, systemImage: Pestana.ritmo.icono) }
            .tag(Pestana.ritmo)
        }
        .tint(Tema.tinta)
        .overlay {
            abajo
                .environment(\.colorScheme, pestana == .hoy && enLaPortada && paisaje.oscuro ? .dark : tema)
                // VoiceOver lee primero la pantalla.
                .accessibilitySortPriority(-1)
        }
        .animation(.smooth(duration: 0.2), value: enLaPortada)
        .sheet(item: $encima) { encima in
            Group {
                switch encima {
                case .nueva: FormularioView(nuevaEn: momento, hoy: hoy, alAgregar: avisar)
                case .elegir:
                    BienvenidaView(hoy: hoy, desde: momento, yaEstan: nombres) {
                        momento = $0
                        self.encima = nil
                    }
                case .ayer: AyerView(ayer: hoy.sumando(-1))
                case .resumen: ResumenDelDiaView(dia: hoy)
                case .avisos: AvisosView(hoy: hoy)
                case .datos: TusDatosView(hoy: hoy)
                case .semana(let lunes): SemanaView(lunes: lunes, hoy: hoy) { self.encima = .nueva }
                }
            }
            // Los avisos y los datos salen del mismo botón.
            .nace(de: encima == .datos ? .avisos : encima, en: espacio)
        }
        .onChange(of: momento) { aviso = nil }
        .task(id: aviso) {
            guard aviso != nil, (try? await Task.sleep(for: .seconds(5))) != nil else { return }
            aviso = nil
        }
        .onChange(of: fase) { _, nueva in
            if nueva == .active { ponerAlDia() }
        }
        .onOpenURL { if let enlace = Enlace($0) { abrir(enlace) } }
        .onChange(of: Avisador.comun.pedido, initial: true) { _, pedido in
            guard let pedido else { return }
            Avisador.comun.pedido = nil
            abrir(pedido)
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in ponerAlDia() }
    }

    /// Las pestañas a la izquierda y el «+» a la derecha, en la misma línea.
    private var abajo: some View {
        HStack(spacing: 0) {
            if #available(iOS 26, *) {
                BarraDePestanas(pestana: $pestana) {
                    // Tocar la pestaña en la que ya se está regresa al inicio.
                    if pestana == .hoy { rutaDeHoy = [] } else { rutaDeRitmo = [] }
                }
                .padding([.horizontal, .bottom], -AlturaDePestanas.borde)
            }
            Spacer(minLength: 0)
            if enLaPortada {
                BotonDeAgregar { encima = .nueva }
                    .origen(Encima.nueva, en: espacio)
                    .transition(.opacity)
            }
        }
        .alBordeDeAbajo(altoDeLaBarra)
    }

    private var paisaje: Paisaje { .deHoy(momento, tema: tema) }

    /// Dentro de un hábito no se agregan actividades.
    private var enLaPortada: Bool {
        pestana == .hoy ? rutaDeHoy.isEmpty : rutaDeRitmo.isEmpty
    }

    private func destino(_ ruta: Ruta, alQuitar: @escaping () -> Void) -> some View {
        switch ruta {
        case .habito(let id): HabitoPorID(id: id, hoy: hoy, alQuitar: alQuitar)
        }
    }

    /// El título va al inicio; el del centro queda solo para el botón de volver.
    @ToolbarContentBuilder
    private func tituloAlInicio(_ pestana: Pestana, _ color: Color) -> some ToolbarContent {
        ToolbarItem(placement: .principal) { Text(verbatim: "").accessibilityHidden(true) }
        TituloEnLaBarra(titulo: pestana.nombre, color: color)
    }

    @ToolbarContentBuilder
    private var barraDeHoy: some ToolbarContent {
        tituloAlInicio(.hoy, paisaje.titulo)
        ToolbarItem(placement: .topBarTrailing) { BotonDeAjustes { encima = $0 }.environment(\.sobreLaNoche, momento == .noche) }
            .origen(Encima.avisos, en: espacio)
        // El primer día no hay ayer que mirar.
        if actividades.contains(where: { $0.existia(antesDe: hoy) }) {
            SeparadorDeBarra()
            ToolbarItem(placement: .topBarTrailing) {
                Button { encima = .ayer } label: { Text("Ayer").font(.system(size: 15, weight: .medium)) }
            }
            .origen(Encima.ayer, en: espacio)
        }
    }

    /// Lo que ya hay en cada momento, para no volver a ofrecerlo.
    private var nombres: [Momento: [String]] {
        let vigentes = actividades.filter { $0.esHabito || $0.toca(hoy) }.sorted { $0.orden < $1.orden }
        return Dictionary(uniqueKeysWithValues: Momento.allCases.map { momento in
            (momento, vigentes.filter { $0.sale(en: momento) }.map(\.nombre))
        })
    }

    /// Lo que pide un widget o un aviso. Si hay algo a medio escribir, no lo interrumpe.
    private func abrir(_ enlace: Enlace) {
        guard encima != .nueva, encima != .elegir else { return }
        ponerAlDia()
        encima = nil
        pestana = .hoy
        switch enlace {
        case .momento(let pedido):
            momento = pedido
            rutaDeHoy = []
        case .habito(let id):
            rutaDeHoy = [.habito(id)]
        case .semana(let lunes):
            pestana = .ritmo
            rutaDeRitmo = []
            encima = .semana(lunes)
        }
    }

    /// Se queda en el momento que se estaba mirando: saltar a otro parecería que se desmarcó todo.
    private func avisar(_ nombre: String, en otro: Momento?) {
        pestana = .hoy
        guard let otro, otro != momento else { return }
        let texto = String(localized: "«\(nombre)» quedó en \(otro.nombre).")
        aviso = texto
        AccessibilityNotification.Announcement(texto).post()
    }

    /// Cambia de día y de momento cuando toca, sin mover a quien está mirando otro momento.
    private func ponerAlDia() {
        let ahora = Date.now
        let dia = Dia.hoy(ahora)
        let delReloj = Momento.actual(ahora)
        if dia != hoy {
            hoy = dia
            rutaDeHoy = []
            rutaDeRitmo = []
        }
        if delReloj != momentoDelReloj {
            momentoDelReloj = delReloj
            momento = delReloj
        }
    }
}

/// El «+», en la esquina de abajo, donde llega el pulgar. Es un botón aparte de las pestañas: agrega, no navega.
private struct BotonDeAgregar: View {
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Tema.sobreHecho)
                .frame(width: AlturaDePestanas.barra, height: AlturaDePestanas.barra)
                .modifier(Redondo())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Nueva actividad")
    }

    private struct Redondo: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 26, *) {
                content.glassEffect(.regular.tint(Tema.hecho).interactive(), in: .circle)
            } else {
                content.background(Tema.hecho, in: .circle)
            }
        }
    }
}

/// El título al inicio de la barra, sin la pieza de vidrio de los botones.
private struct TituloEnLaBarra: ToolbarContent {
    let titulo: String
    let color: Color

    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            ToolbarItem(placement: .topBarLeading) { texto }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { texto }
        }
    }

    private var texto: some View {
        Text(titulo)
            .font(.system(size: 24, weight: .bold))
            .foregroundStyle(color)
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
    }
}

private extension View {
    /// Se mide desde el borde de la pantalla. Antes de iOS 26, encima de la barra del sistema, que ocupa todo el ancho.
    func alBordeDeAbajo(_ altoDeLaBarra: CGFloat) -> some View {
        let abajo: CGFloat = if #available(iOS 26, *) { AlturaDePestanas.borde } else { altoDeLaBarra + 12 }
        return padding(.bottom, abajo)
            .padding(.horizontal, Tema.margen)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea()
    }
}

#if DEBUG
#Preview {
    PrincipalView().modelContainer(try! Demostracion.contenedor())
}
#endif
