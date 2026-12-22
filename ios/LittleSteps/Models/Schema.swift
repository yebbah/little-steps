import Foundation
import SwiftData

/// Version 1 of the data model (spine AD-13). Empty until Epic 27 adds the models. Every later change adds
/// a new `VersionedSchema` and a stage in `LittleStepsMigrationPlan`; a shipped version is never edited.
enum LittleStepsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [] }
}

/// The migration plan for every schema version, oldest first.
enum LittleStepsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LittleStepsSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
