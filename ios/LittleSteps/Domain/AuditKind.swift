import Foundation

/// What an `AuditEvent` records. Stored as a raw string (spine AD-13).
nonisolated enum AuditKind: String, Codable, CaseIterable, Sendable {
    case familyCreated
    case consentGiven
    case weekStartChanged
    case displayNameChanged
    case childProfileSaved
    case careTeamMemberAdded
    case careTeamMemberEdited
    case promptLevelChanged
    case statusTermChanged
    case goalPeriodStarted
    case goalCreated
    case goalEdited
    case goalReviewStatusChanged
    case goalClosed
    case strategySaved
    case restrictionSaved
    case restrictionRetired
}
