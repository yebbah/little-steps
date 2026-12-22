import Foundation

/// Where a Care Team Member works with the child. Stored as a raw string (spine AD-13).
nonisolated enum CareSetting: String, Codable, CaseIterable, Sendable {
    case clinic
    case school
    case homeVisit
    case online

    static let `default`: CareSetting = .clinic
}
