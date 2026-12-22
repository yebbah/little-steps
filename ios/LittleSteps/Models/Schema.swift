import Foundation
import SwiftData

/// Version 1 of the data model (spine AD-13). Epic 27 adds the models here while it is unreleased. Every later change adds
/// a new `VersionedSchema` and a stage in `LittleStepsMigrationPlan`; a shipped version is never edited.
enum LittleStepsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [
        Family.self, Caregiver.self, AuditEvent.self,
        ChildProfile.self, Sensitivity.self, ChildProfileRevision.self,
        CareTeamMember.self, CareTeamMemberRevision.self,
        PromptLevel.self, PromptLevelMapping.self, StatusVocabularyTerm.self,
        GoalPeriod.self, Goal.self, GoalRevision.self,
        Strategy.self, Restriction.self, StrategyRevision.self, RestrictionRevision.self,
    ] }
}

/// The migration plan for every schema version, oldest first.
enum LittleStepsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [LittleStepsSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
