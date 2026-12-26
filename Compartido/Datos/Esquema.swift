import SwiftData

/// Cómo se guardan los datos, con número de versión.
///
/// Antes de cambiar `Actividad` o `Marca` en una versión nueva: copiar aquí dentro cómo eran (como
/// `EsquemaV1.Actividad`), crear `EsquemaV2` con las actuales y anotar en `PlanDeMigracion` cómo se pasa de una a otra.
/// Así, quien actualiza conserva todo aunque se salte versiones.
enum EsquemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Actividad.self, Marca.self] }
}

enum PlanDeMigracion: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [EsquemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
