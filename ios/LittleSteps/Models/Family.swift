import Foundation
import SwiftData

/// The one Family on this phone (spine AD-2). Owns its records with `.cascade`.
@Model
final class Family {
    var id: UUID = UUID()
    var weekStartRaw: String = Weekday.default.rawValue
    /// The rule before the last change, until `weekStartEffectiveFrom`; `""` = none.
    var previousWeekStartRaw: String = ""
    /// ISO `yyyy-MM-dd` date the current rule starts; `""` = none.
    var weekStartEffectiveFrom: String = ""
    var restrictionSetVersion: Int = 0
    var consentVersion: String = ""
    var consentedAt: Date = Date(timeIntervalSince1970: 0)
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    @Relationship(deleteRule: .cascade, inverse: \Caregiver.family) var caregivers: [Caregiver] = []
    @Relationship(deleteRule: .cascade, inverse: \AuditEvent.family) var auditEvents: [AuditEvent] = []
    @Relationship(deleteRule: .cascade, inverse: \ChildProfile.family) var childProfiles: [ChildProfile] = []
    @Relationship(deleteRule: .cascade, inverse: \CareTeamMember.family) var careTeamMembers: [CareTeamMember] = []
    @Relationship(deleteRule: .cascade, inverse: \PromptLevel.family) var promptLevels: [PromptLevel] = []
    @Relationship(deleteRule: .cascade, inverse: \PromptLevelMapping.family) var promptLevelMappings: [PromptLevelMapping] = []
    @Relationship(deleteRule: .cascade, inverse: \StatusVocabularyTerm.family) var statusTerms: [StatusVocabularyTerm] = []
    @Relationship(deleteRule: .cascade, inverse: \ChildProfileRevision.family) var childProfileRevisions: [ChildProfileRevision] = []
    @Relationship(deleteRule: .cascade, inverse: \CareTeamMemberRevision.family) var careTeamMemberRevisions: [CareTeamMemberRevision] = []
    @Relationship(deleteRule: .cascade, inverse: \GoalPeriod.family) var goalPeriods: [GoalPeriod] = []
    @Relationship(deleteRule: .cascade, inverse: \Goal.family) var goals: [Goal] = []
    @Relationship(deleteRule: .cascade, inverse: \GoalRevision.family) var goalRevisions: [GoalRevision] = []
    @Relationship(deleteRule: .cascade, inverse: \Strategy.family) var strategies: [Strategy] = []
    @Relationship(deleteRule: .cascade, inverse: \Restriction.family) var restrictions: [Restriction] = []
    @Relationship(deleteRule: .cascade, inverse: \StrategyRevision.family) var strategyRevisions: [StrategyRevision] = []
    @Relationship(deleteRule: .cascade, inverse: \RestrictionRevision.family) var restrictionRevisions: [RestrictionRevision] = []

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var weekStart: Weekday? {
        get { Weekday(rawValue: weekStartRaw) }
        set { if let newValue { weekStartRaw = newValue.rawValue } }
    }

    var previousWeekStart: Weekday? { Weekday(rawValue: previousWeekStartRaw) }

    init(id: UUID = UUID(), consentVersion: String, consentedAt: Date, createdAt: Date) {
        self.id = id
        self.consentVersion = consentVersion
        self.consentedAt = consentedAt
        self.createdAt = createdAt
    }
}
