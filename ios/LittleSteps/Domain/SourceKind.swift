import Foundation

/// Who a Goal is from (spine AD-9). Stored as a raw string (spine AD-13).
nonisolated enum SourceKind: String, Codable, CaseIterable, Sendable {
    case careTeamMember
    case caregiver
}
