import Foundation

/// Whether a Goal Period is the current one. Stored as a raw string (spine AD-13).
nonisolated enum PeriodStatus: String, Codable, CaseIterable, Sendable {
    case open
    case closed
}
