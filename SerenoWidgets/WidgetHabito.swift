import AppIntents
import SwiftUI
import WidgetKit

/// Las últimas cuatro semanas de un hábito.
struct WidgetHabito: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Habito", intent: ElegirHabito.self, provider: ProveedorDeHabito()) { entrada in
            VistaHabito(foto: entrada.foto)
        }
        .configurationDisplayName("Un hábito")
        .description("Sus últimas cuatro semanas. Mantén presionado el widget para elegir cuál.")
        .supportedFamilies([.systemSmall])
    }
}

struct ElegirHabito: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Elegir hábito"

    @Parameter(title: "Hábito") var habito: HabitoElegible?
}

struct HabitoElegible: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Hábito"
    static let defaultQuery = BuscadorDeHabitos()

    let id: UUID
    let nombre: String
    let momento: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(nombre)", subtitle: "\(momento)")
    }
}

struct BuscadorDeHabitos: EntityQuery {
    func entities(for ids: [UUID]) async throws -> [HabitoElegible] {
        try todos().filter { ids.contains($0.id) }
    }

    func suggestedEntities() async throws -> [HabitoElegible] {
        try todos()
    }

    private func todos() throws -> [HabitoElegible] {
        try Deposito.leer { actividades in
            Momento.allCases.flatMap { momento in
                actividades.filter { $0.esHabito && $0.momento == momento }.sorted { $0.orden < $1.orden }
                    .map { HabitoElegible(id: $0.id, nombre: $0.nombre, momento: momento.nombre) }
            }
        } ?? []
    }
}

struct FotoDeHabito: Sendable {
    let id: UUID
    let nombre: String
    let semanas: [[Cuadro]]
    let detalle: String

    init(id: UUID, nombre: String, semanas: [[Cuadro]], detalle: String) {
        self.id = id
        self.nombre = nombre
        self.semanas = semanas
        self.detalle = detalle
    }

    init(_ actividad: Actividad, hoy: Dia) {
        self.init(
            id: actividad.id,
            nombre: actividad.nombre,
            semanas: actividad.cuadricula(semanas: 4, hoy: hoy),
            detalle: actividad.pausa(en: hoy) != nil ? String(localized: "En pausa")
                : actividad.veces == 0 ? String(localized: "Aún sin marcar") : String(localized: "\(actividad.veces) veces")
        )
    }

    static var ejemplo: FotoDeHabito {
        let dias: [Cuadro] = "1110110111101011111101".map { $0 == "1" ? .hecho : .sinHacer }
            + [.hoy] + Array(repeating: .fuera, count: 5)
        return FotoDeHabito(
            id: UUID(), nombre: String(localized: "Leer"),
            semanas: (0..<4).map { Array(dias[$0 * 7..<$0 * 7 + 7]) }, detalle: String(localized: "\(40) veces")
        )
    }
}

struct EntradaDeHabito: TimelineEntry {
    let date: Date
    let foto: FotoDeHabito?
}

struct ProveedorDeHabito: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> EntradaDeHabito {
        EntradaDeHabito(date: .now, foto: .ejemplo)
    }

    func snapshot(for eleccion: ElegirHabito, in context: Context) async -> EntradaDeHabito {
        let entrada = entradas([.now], eleccion)[0]
        return context.isPreview && entrada.foto == nil ? EntradaDeHabito(date: .now, foto: .ejemplo) : entrada
    }

    func timeline(for eleccion: ElegirHabito, in context: Context) async -> Timeline<EntradaDeHabito> {
        let ahora = Date.now
        // Solo cambia sola al empezar el día, a las 4:00.
        let manana = Momento.cambios(desde: ahora, cuantos: 3).filter { Dia(fecha: $0) != Dia(fecha: ahora) }.prefix(1)
        return Timeline(entries: entradas([ahora] + manana, eleccion), policy: .atEnd)
    }

    /// Si aún no se elige uno, el primero de la lista: uno que no cambie al marcar.
    private func entradas(_ fechas: [Date], _ eleccion: ElegirHabito) -> [EntradaDeHabito] {
        let leidas = try? Deposito.leer { actividades in
            let habitos = actividades.filter(\.esHabito)
            let elegido = if let id = eleccion.habito?.id {
                habitos.first { $0.id == id }
            } else {
                Momento.allCases.lazy.compactMap { m in
                    habitos.filter { $0.momento == m }.min { $0.orden < $1.orden }
                }.first
            }
            return fechas.map { fecha in
                EntradaDeHabito(date: fecha, foto: elegido.map { FotoDeHabito($0, hoy: Dia(fecha: fecha)) })
            }
        }
        return leidas ?? fechas.map { EntradaDeHabito(date: $0, foto: nil) }
    }
}

private struct VistaHabito: View {
    let foto: FotoDeHabito?

    @Environment(\.widgetRenderingMode) private var modo

    var body: some View {
        let paleta = Paleta(modo)
        Group {
            if let foto {
                VStack(alignment: .leading, spacing: 0) {
                    Text(foto.nombre)
                        .texto(18, .semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(paleta.tinta)
                    Spacer(minLength: 4)
                    VStack(spacing: 5) {
                        ForEach(Array(foto.semanas.enumerated()), id: \.offset) { _, semana in
                            HStack(spacing: 0) {
                                ForEach(Array(semana.enumerated()), id: \.offset) { i, cuadro in
                                    if i > 0 { Spacer(minLength: 0) }
                                    CuadroDeDia(cuadro: cuadro, hecho: paleta.hecho, vacio: paleta.vacio, tinta: paleta.tinta, radio: 4)
                                        .frame(width: 13, height: 13)
                                }
                            }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Últimas cuatro semanas: \(foto.semanas.joined().count { $0 == .hecho }) días")
                    Spacer(minLength: 4)
                    Text(foto.detalle)
                        .texto(14)
                        .foregroundStyle(paleta.secundario)
                }
            } else {
                Text("Elige un hábito para verlo aquí")
                    .texto(16, .semibold)
                    .foregroundStyle(paleta.tinta)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .enWidget()
        .widgetURL(foto.map { Enlace.habito($0.id).url })
    }
}
