import Foundation

/// A Care Team Member's role. Stored as a raw string (spine AD-13).
nonisolated enum CareRole: String, Codable, CaseIterable, Sendable {
    case slp
    case ot
    case earlyInterventionTeacher
    case other

    static let `default`: CareRole = .other
}
