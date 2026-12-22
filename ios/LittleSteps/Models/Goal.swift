import Foundation
import SwiftData

/// A Goal with its Source, origin and Review Status. Revisioned (spine AD-5, AD-9).
/// `originalText` is write-once; a Caregiver's edit goes in `caregiverText`.
@Model
final class Goal {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var domain: String = ""
    var originalText: String = ""
    /// `""` = none.
    var caregiverText: String = ""
    var sourceKindRaw: String = SourceKind.careTeamMember.rawValue
    var sourceID: UUID = UUID()
    var originRaw: String = GoalOrigin.prescribed.rawValue
    var typeRaw: String = GoalType.narrative.rawValue
    var parentGoalID: UUID?
    /// `""` = no Criterion.
    var criterionKindRaw: String = ""
    var criterionTarget: Int = 0
    /// Trials only, else 0.
    var criterionOutOf: Int = 0
    var criterionPromptLevelID: UUID?
    /// The Prompt Level's ordinal when the Criterion was saved.
    var criterionPromptLevelOrdinal: Int = 0
    var context: String = ""
    var periodID: UUID = UUID()
    var pastPeriodIDs: [UUID] = []
    var baseline: String = ""
    var reviewStatusRaw: String = ReviewStatus.confirmed.rawValue
    var revisedFrom: UUID?
    var proposedTo: UUID?
    var lineageRaw: String = Lineage.new.rawValue
    var retired: Bool = false
    var closedAt: Date?
    var latestRevisionID: UUID?
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var sourceKind: SourceKind? { SourceKind(rawValue: sourceKindRaw) }
    var origin: GoalOrigin? { GoalOrigin(rawValue: originRaw) }
    var type: GoalType? { GoalType(rawValue: typeRaw) }
    var criterionKind: CriterionKind? { CriterionKind(rawValue: criterionKindRaw) }
    var reviewStatus: ReviewStatus? { ReviewStatus(rawValue: reviewStatusRaw) }
    var lineage: Lineage? {
        get { Lineage(rawValue: lineageRaw) }
        set { if let newValue { lineageRaw = newValue.rawValue } }
    }

    /// The Caregiver's wording, or the original when there is none.
    var displayText: String {
        caregiverText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? originalText : caregiverText
    }

    /// A closed Goal (revised away or retired) is read-only.
    var isClosed: Bool { closedAt != nil || retired }

    init(id: UUID = UUID(), familyID: UUID, createdAt: Date) {
        self.id = id
        self.familyID = familyID
        self.createdAt = createdAt
    }
}

extension Goal: Revisioned {}
