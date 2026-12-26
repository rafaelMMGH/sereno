import AppIntents
import SwiftData

/// El check de los widgets. Lleva el día y el resultado que se veían al tocar:
/// si el widget está atrasado o se toca dos veces, no marca otra cosa.
struct Marcar: AppIntent {
    static let title: LocalizedStringResource = "Marcar una actividad"
    static let isDiscoverable = false

    @Parameter(title: "Actividad") var actividad: String
    @Parameter(title: "Día") var dia: String
    @Parameter(title: "Hecha") var hecha: Bool

    init() {}

    init(_ cosa: ResumenDeMomento.Cosa, en dia: Dia) {
        actividad = cosa.id.uuidString
        self.dia = dia.clave
        hecha = !cosa.hecha
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let contenedor = try Deposito.abrirSiExiste() else { return .result() }
        let todas = try contenedor.mainContext.fetch(FetchDescriptor<Actividad>())
        if let elegida = todas.first(where: { $0.id.uuidString == actividad }) {
            try Diario(contexto: contenedor.mainContext).marcar(elegida, hecha: hecha, en: Dia(clave: dia))
            CambiosDeWidget.anotar()
            await Agenda.terminar()
        }
        return .result()
    }
}
