import Foundation

/// A Structured Goal has a Criterion; a Narrative one does not. Stored as a raw string (spine AD-13).
nonisolated enum GoalType: String, Codable, CaseIterable, Sendable {
    case structured
    case narrative
}
