import Foundation

/// Where a parent-proposed Goal is in review with the Care Team. Moves forward only, in this order.
nonisolated enum ReviewStatus: String, Codable, CaseIterable, Sendable, Comparable {
    case proposed
    case discussed
    case confirmed

    private var rank: Int {
        switch self {
        case .proposed: 0
        case .discussed: 1
        case .confirmed: 2
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rank < rhs.rank }
}
