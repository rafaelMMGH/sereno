import Foundation
import SQLite3
import SwiftData

/// Los datos de un día, guardados aparte.
struct Copia: Identifiable, Equatable, Sendable {
    let dia: Dia
    let archivo: URL

    var id: String { dia.clave }
}

/// Una copia por día de uso, por si alguna vez los datos no se pueden abrir. Se quedan las últimas cinco.
struct Copias: Sendable {
    static let cuantas = 5

    let carpeta: URL

    enum Fallo: Error { case noSePudoCopiar, noEsDeSereno }

    /// Lo que había antes de volver a una copia, por si se cambia de idea. Solo el último.
    var deAntes: URL { carpeta.appending(path: "antes.sereno") }

    /// De la más reciente a la más vieja.
    var todas: [Copia] {
        let archivos = (try? FileManager.default.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: nil)) ?? []
        return archivos
            .filter { $0.pathExtension == "copia" }
            .map { Copia(dia: Dia(clave: $0.deletingPathExtension().lastPathComponent), archivo: $0) }
            .sorted { $1.dia < $0.dia }
    }

    /// Solo se llama con datos que ya se pudieron abrir: así una copia nunca nace dañada.
    func guardar(_ datos: URL, hoy: Dia) throws {
        let destino = carpeta.appending(path: hoy.clave + ".copia")
        let discos = FileManager.default
        guard !discos.fileExists(atPath: destino.path) else { return }
        try discos.createDirectory(at: carpeta, withIntermediateDirectories: true)
        // Con otro nombre hasta que esté completa.
        let parcial = carpeta.appending(path: "parcial")
        try? discos.removeItem(at: parcial)
        try Self.copiar(de: datos, a: parcial)
        try discos.moveItem(at: parcial, to: destino)
        for vieja in todas.dropFirst(Self.cuantas) { try? discos.removeItem(at: vieja.archivo) }
    }

    /// Pone la copia en el lugar de los datos. Los que no abrían no se borran: quedan apartados.
    func reponer(_ copia: Copia, en datos: URL, ahora: Date = .now) throws {
        let discos = FileManager.default
        let nueva = carpeta.appending(path: "parcial")
        try? discos.removeItem(at: nueva)
        try discos.copyItem(at: copia.archivo, to: nueva)
        let apartados = carpeta.appending(path: "apartados-\(Int(ahora.timeIntervalSince1970))")
        for cola in ["-shm", "-wal", ""] where discos.fileExists(atPath: datos.path + cola) {
            try discos.moveItem(atPath: datos.path + cola, toPath: apartados.path + cola)
        }
        try discos.moveItem(at: nueva, to: datos)
    }

    /// Abre una copia para verla o traer lo suyo. El archivo no se toca: si es de una versión anterior,
    /// se pone al día en otro lugar, que se borra al terminar.
    static func abrir<R>(_ copia: URL, _ usar: (ModelContext) throws -> R) throws -> R {
        let discos = FileManager.default
        let carpeta = discos.temporaryDirectory.appending(path: UUID().uuidString)
        try discos.createDirectory(at: carpeta, withIntermediateDirectories: true)
        defer { try? discos.removeItem(at: carpeta) }
        let archivo = carpeta.appending(path: "copia.store")
        try discos.copyItem(at: copia, to: archivo)
        guard esDeSereno(archivo) else { throw Fallo.noEsDeSereno }
        let contenedor = try Deposito.contenedor(archivo)
        return try withExtendedLifetime(contenedor) { try usar(ModelContext(contenedor)) }
    }

    /// Sin esto, cualquier otro archivo se abriría como una base vacía.
    private static func esDeSereno(_ archivo: URL) -> Bool {
        var base: OpaquePointer?, consulta: OpaquePointer?
        defer {
            sqlite3_finalize(consulta)
            sqlite3_close(base)
        }
        let tablas = "SELECT count(*) FROM sqlite_master WHERE type = 'table' AND name IN ('ZACTIVIDAD', 'ZMARCA')"
        return sqlite3_open_v2(archivo.path, &base, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK
            && sqlite3_prepare_v2(base, tablas, -1, &consulta, nil) == SQLITE_OK
            && sqlite3_step(consulta) == SQLITE_ROW && sqlite3_column_int(consulta, 0) == 2
    }

    /// SQLite hace la copia: así sale completa aunque un widget esté guardando en ese momento.
    static func copiar(de datos: URL, a destino: URL) throws {
        var origen: OpaquePointer?, copia: OpaquePointer?
        defer {
            sqlite3_close(origen)
            sqlite3_close(copia)
        }
        guard sqlite3_open_v2(datos.path, &origen, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK,
              sqlite3_open_v2(destino.path, &copia, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK,
              let paso = sqlite3_backup_init(copia, "main", origen, "main")
        else { throw Fallo.noSePudoCopiar }
        sqlite3_backup_step(paso, -1)
        guard sqlite3_backup_finish(paso) == SQLITE_OK else { throw Fallo.noSePudoCopiar }
    }
}

/// Lo que hay en una base, para saber a qué se vuelve.
struct Contenido: Equatable, Sendable {
    /// Los hábitos: lo de «Solo hoy» de otros días ya no se ve en ninguna parte.
    var actividades = 0
    var marcas = 0
    /// Desde cuándo.
    var desde: Dia?

    init(_ contexto: ModelContext) throws {
        let todas = try contexto.fetch(FetchDescriptor<Actividad>())
        actividades = todas.count(where: \.esHabito)
        marcas = try contexto.fetchCount(FetchDescriptor<Marca>())
        desde = todas.map(\.inicio).min()
    }
}

extension Deposito {
    static var copias: Copias { Copias(carpeta: URL.applicationSupportDirectory.appending(path: "Copias")) }
}
