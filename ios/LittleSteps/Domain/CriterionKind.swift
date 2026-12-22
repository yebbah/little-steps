import Foundation

/// How a Criterion is measured. Stored as a raw string (spine AD-13).
nonisolated enum CriterionKind: String, Codable, CaseIterable, Sendable {
    case trials
    case duration
    case newItemsCount
    case frequency
}
