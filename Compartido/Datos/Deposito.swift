import Foundation
import SwiftData
import WidgetKit

/// Dónde viven los datos: un solo archivo que leen y escriben la app y los widgets.
enum Deposito {
    static let grupo = "group.app.sereno.Sereno"

    private static var compartido: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: grupo)?
            .appending(path: "Sereno.store")
    }

    /// Donde se guardaba antes de los widgets.
    private static var anterior: URL {
        URL.applicationSupportDirectory.appending(path: "default.store")
    }

    /// Para la app. La primera vez trae los datos de antes; si no se puede, sigue usando los de siempre.
    static func abrir() throws -> ModelContainer {
        if let compartido { try? mudar(de: anterior, a: compartido) }
        return try contenedor(enUso)
    }

    /// El archivo de los datos. Es el de siempre solo si no se pudo mudar.
    static var enUso: URL {
        guard let compartido else { return anterior }
        let archivos = FileManager.default
        let sinMudar = !archivos.fileExists(atPath: compartido.path) && archivos.fileExists(atPath: anterior.path)
        return sinMudar ? anterior : compartido
    }

    /// Vacío y sin guardar nada, para cuando no hay de dónde leer.
    static func enMemoria() -> ModelContainer {
        // Sin archivo de por medio no hay qué pueda fallar.
        try! ModelContainer(for: Actividad.self, Marca.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    /// Para los widgets: nunca crean el archivo, porque la app aún tendría que mudar los datos.
    static func abrirSiExiste() throws -> ModelContainer? {
        guard let compartido, FileManager.default.fileExists(atPath: compartido.path) else { return nil }
        return try contenedor(compartido)
    }

    /// Lee las actividades para un widget. Sin valor si la app aún no se ha abierto.
    /// Las actividades solo sirven dentro de `usar`: fuera ya no hay de dónde leerlas.
    static func leer<R>(_ usar: ([Actividad]) -> R) throws -> R? {
        guard let contenedor = try abrirSiExiste() else { return nil }
        let contexto = ModelContext(contenedor)
        let actividades = try contexto.fetch(FetchDescriptor<Actividad>())
        return withExtendedLifetime(contexto) { usar(actividades) }
    }

    /// Copia la base y deja la original intacta. El archivo principal llega al final:
    /// si algo se interrumpe, la próxima vez se vuelve a empezar.
    static func mudar(de viejo: URL, a nuevo: URL) throws {
        let archivos = FileManager.default
        guard !archivos.fileExists(atPath: nuevo.path), archivos.fileExists(atPath: viejo.path) else { return }
        for cola in ["-wal", "-shm", ".copia"] {
            try? archivos.removeItem(atPath: nuevo.path + cola)
        }
        if archivos.fileExists(atPath: viejo.path + "-wal") {
            try archivos.copyItem(atPath: viejo.path + "-wal", toPath: nuevo.path + "-wal")
        }
        try archivos.copyItem(atPath: viejo.path, toPath: nuevo.path + ".copia")
        try archivos.moveItem(atPath: nuevo.path + ".copia", toPath: nuevo.path)
    }

    static func contenedor(_ archivo: URL) throws -> ModelContainer {
        let esquema = Schema(versionedSchema: EsquemaV2.self)
        return try ModelContainer(
            for: esquema, migrationPlan: PlanDeMigracion.self, configurations: ModelConfiguration(schema: esquema, url: archivo)
        )
    }
}

/// Cuántas veces se marcó algo desde un widget, para que la app sepa que debe volver a leer.
enum CambiosDeWidget {
    private static var ajustes: UserDefaults? { UserDefaults(suiteName: Deposito.grupo) }

    static var cuantos: Int { ajustes?.integer(forKey: "cambiosDeWidget") ?? 0 }

    static func anotar() { ajustes?.set(cuantos + 1, forKey: "cambiosDeWidget") }
}

/// Lo que abre un widget al tocarlo fuera de sus botones.
enum Enlace: Equatable {
    case momento(Momento)
    case habito(UUID)
    /// El resumen de la semana que empieza ese lunes.
    case semana(Dia)

    var url: URL {
        switch self {
        case .momento(let m): URL(string: "sereno://momento/\(m.rawValue)")!
        case .habito(let id): URL(string: "sereno://habito/\(id.uuidString)")!
        case .semana(let lunes): URL(string: "sereno://semana/\(lunes.clave)")!
        }
    }

    init?(_ url: URL) {
        guard url.scheme == "sereno" else { return nil }
        switch url.host() {
        case "momento":
            guard let m = Momento(rawValue: url.lastPathComponent) else { return nil }
            self = .momento(m)
        case "habito":
            guard let id = UUID(uuidString: url.lastPathComponent) else { return nil }
            self = .habito(id)
        case "semana":
            guard let lunes = Dia(escrito: url.lastPathComponent)?.lunes else { return nil }
            self = .semana(lunes)
        default: return nil
        }
    }
}
