import Foundation
import SwiftData

/// A stretch of therapy planning for one Care Team Member. A member has at most one open period (spine AD-9, FR-6).
@Model
final class GoalPeriod {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var memberID: UUID = UUID()
    /// ISO `yyyy-MM-dd`.
    var startDate: String = ""
    /// ISO `yyyy-MM-dd`.
    var endDate: String = ""
    /// `""` = none.
    var label: String = ""
    var statusRaw: String = PeriodStatus.open.rawValue
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var status: PeriodStatus? {
        get { PeriodStatus(rawValue: statusRaw) }
        set { if let newValue { statusRaw = newValue.rawValue } }
    }

    var start: LocalDate? { LocalDate(iso: startDate) }
    var end: LocalDate? { LocalDate(iso: endDate) }

    init(id: UUID = UUID(), familyID: UUID, memberID: UUID, start: LocalDate, end: LocalDate, label: String, createdAt: Date) {
        self.id = id
        self.familyID = familyID
        self.memberID = memberID
        self.startDate = start.isoString
        self.endDate = end.isoString
        self.label = label
        self.createdAt = createdAt
    }
}
