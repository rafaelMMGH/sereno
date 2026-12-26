import Foundation
import SwiftData

/// Cómo se guardan los datos, con número de versión.
///
/// Antes de cambiar `Actividad` o `Marca` en una versión nueva: copiar aquí dentro cómo eran (como
/// `EsquemaV1.Actividad`), crear el esquema que sigue con las actuales y anotar en `PlanDeMigracion` cómo se pasa
/// de una a otra. Así, quien actualiza conserva todo aunque se salte versiones.
enum EsquemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Actividad.self, Marca.self] }

    @Model
    final class Actividad {
        var id: UUID
        var nombre: String
        var iconoClave: String?
        var momentoClave: String
        var orden: Int
        var dias: [Int]
        var descansosRechazados: [Int] = []
        var pausas: [Pausa] = []
        var unicoDia: String?
        var despuesDe: UUID?
        var espera: Int?
        var creadaEl: String
        @Relationship(deleteRule: .cascade, inverse: \Marca.actividad)
        var marcas: [Marca] = []

        init(id: UUID, nombre: String, momento: String, orden: Int, dias: [Int], creadaEl: String) {
            self.id = id
            self.nombre = nombre
            momentoClave = momento
            self.orden = orden
            self.dias = dias
            self.creadaEl = creadaEl
        }
    }

    @Model
    final class Marca {
        var dia: String
        var cuando: Date?
        var actividad: Actividad?

        init(dia: String, cuando: Date?, actividad: Actividad) {
            self.dia = dia
            self.cuando = cuando
            self.actividad = actividad
        }
    }
}

/// Varias veces al día, algunas veces por semana y lo que dura todo el día.
enum EsquemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Actividad.self, Marca.self] }
}

enum PlanDeMigracion: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [EsquemaV1.self, EsquemaV2.self] }
    /// Solo hay campos nuevos, y todos dicen de entrada lo que ya era: una vez al día.
    static var stages: [MigrationStage] { [.lightweight(fromVersion: EsquemaV1.self, toVersion: EsquemaV2.self)] }
}
