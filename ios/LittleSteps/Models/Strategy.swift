import Foundation
import SwiftData

/// A way of working towards one or more Goals. Revisioned (spine AD-5, AD-9). `originalText` is write-once;
/// a Caregiver's edit goes in `caregiverText`.
@Model
final class Strategy {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var originalText: String = ""
    /// `""` = none.
    var caregiverText: String = ""
    var sourceKindRaw: String = SourceKind.careTeamMember.rawValue
    var sourceID: UUID = UUID()
    var originRaw: String = GoalOrigin.prescribed.rawValue
    /// The Goals it is attached to (at least one).
    var goalIDs: [UUID] = []
    var latestRevisionID: UUID?
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var sourceKind: SourceKind? { SourceKind(rawValue: sourceKindRaw) }
    var origin: GoalOrigin? { GoalOrigin(rawValue: originRaw) }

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

extension Strategy: Revisioned {}
