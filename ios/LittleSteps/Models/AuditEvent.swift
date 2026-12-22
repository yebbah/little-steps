import Foundation
import SwiftData

/// One entry of the audit log: IDs, a raw enum string and timestamps only, never content.
@Model
final class AuditEvent {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var kindRaw: String = AuditKind.familyCreated.rawValue
    var subjectID: UUID?
    var caregiverID: UUID = UUID()
    var at: Date = Date(timeIntervalSince1970: 0)

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var kind: AuditKind? {
        get { AuditKind(rawValue: kindRaw) }
        set { if let newValue { kindRaw = newValue.rawValue } }
    }

    init(id: UUID = UUID(), familyID: UUID, kind: AuditKind, subjectID: UUID?, caregiverID: UUID, at: Date) {
        self.id = id
        self.familyID = familyID
        self.kindRaw = kind.rawValue
        self.subjectID = subjectID
        self.caregiverID = caregiverID
        self.at = at
    }
}
