import Foundation

/// How a Goal relates to the previous Goal Period. Stored as a raw string (spine AD-13).
nonisolated enum Lineage: String, Codable, CaseIterable, Sendable {
    case new
    case carriedOver
    case revised
}
