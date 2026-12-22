import Foundation

/// Where a Goal came from (spine AD-9). Stored as a raw string (spine AD-13).
nonisolated enum GoalOrigin: String, Codable, CaseIterable, Sendable {
    case prescribed
    case curated
    case aiSuggested
    case parentProposed
}
