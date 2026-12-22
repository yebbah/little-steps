import Foundation

/// What an `AuditEvent` records. Stored as a raw string (spine AD-13).
nonisolated enum AuditKind: String, Codable, CaseIterable, Sendable {
    case familyCreated
    case weekStartChanged
}
