import Foundation
import SwiftData

/// Something the care team said to avoid. Revisioned, retire-only (spine AD-5, AD-9, AD-10). `originalText` is
/// write-once; a Caregiver's edit goes in `caregiverText`. No Goals means Family-level.
@Model
final class Restriction {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var originalText: String = ""
    /// `""` = none.
    var caregiverText: String = ""
    var sourceKindRaw: String = SourceKind.careTeamMember.rawValue
    var sourceID: UUID = UUID()
    var originRaw: String = GoalOrigin.prescribed.rawValue
    /// The Goals it is attached to; empty = Family-level.
    var goalIDs: [UUID] = []
    /// Extra phrases the Guardrail matches, used as given.
    var avoidTerms: [String] = []
    /// A retired Restriction is kept for history and is not in the Restriction set.
    var retiredAt: Date?
    var latestRevisionID: UUID?
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var sourceKind: SourceKind? { SourceKind(rawValue: sourceKindRaw) }
    var origin: GoalOrigin? { GoalOrigin(rawValue: originRaw) }
    var isRetired: Bool { retiredAt != nil }

    /// The Caregiver's wording, or the original when there is none.
    var displayText: String {
        caregiverText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? originalText : caregiverText
    }

    init(id: UUID = UUID(), familyID: UUID, createdAt: Date) {
        self.id = id
        self.familyID = familyID
        self.createdAt = createdAt
    }
}

extension Restriction: Revisioned {}
