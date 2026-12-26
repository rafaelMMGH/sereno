import Foundation
import WidgetKit

struct Entrada: TimelineEntry {
    let date: Date
    /// Sin valor cuando la app aún no se ha abierto.
    let resumen: ResumenDeMomento?
}

/// Lo de ahora y lo de los próximos cambios de momento, para que el widget cambie solo.
struct Proveedor: TimelineProvider {
    func placeholder(in context: Context) -> Entrada {
        Entrada(date: .now, resumen: .ejemplo)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entrada) -> Void) {
        let entrada = entradas([.now])[0]
        let vacia = entrada.resumen?.cosas.isEmpty ?? true
        completion(context.isPreview && vacia ? Entrada(date: .now, resumen: .ejemplo) : entrada)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        let ahora = Date.now
        completion(Timeline(entries: entradas([ahora] + Momento.cambios(desde: ahora, cuantos: 3)), policy: .atEnd))
    }

    private func entradas(_ fechas: [Date]) -> [Entrada] {
        let leidas = try? Deposito.leer { actividades in
            fechas.map { Entrada(date: $0, resumen: ResumenDeMomento(actividades, fecha: $0)) }
        }
        return leidas ?? fechas.map { Entrada(date: $0, resumen: nil) }
    }
}

extension ResumenDeMomento {
    static var ejemplo: ResumenDeMomento {
        let cosas = [("Tender la cama", true), ("Bañarme", true), ("Desayunar", false), ("Lavarme los dientes", false), ("Tomar agua", false)]
        return ResumenDeMomento(dia: .hoy(), momento: .manana, cosas: cosas.map { nombre, hecha in
            Cosa(id: UUID(), nombre: nombre, hecha: hecha, semana: Array(repeating: .hecha, count: 6) + [hecha ? .hecha : .pendiente])
        })
    }
}
