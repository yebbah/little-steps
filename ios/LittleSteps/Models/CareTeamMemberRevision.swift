import Foundation
import SwiftData

/// A full snapshot of a `CareTeamMember` (spine AD-5). Never edited or deleted.
@Model
final class CareTeamMemberRevision {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var aggregateID: UUID = UUID()
    var caregiverID: UUID = UUID()
    var recordedAt: Date = Date(timeIntervalSince1970: 0)
    var basedOnRevisionID: UUID?
    var kindRaw: String = RevisionKind.created.rawValue
    var snapshot: Data = Data()

    init(aggregateID: UUID, caregiverID: UUID, recordedAt: Date, basedOnRevisionID: UUID?, kind: RevisionKind, snapshot: Data) {
        self.aggregateID = aggregateID
        self.caregiverID = caregiverID
        self.recordedAt = recordedAt
        self.basedOnRevisionID = basedOnRevisionID
        self.kindRaw = kind.rawValue
        self.snapshot = snapshot
    }
}

extension CareTeamMemberRevision: RevisionModel {}
extension CareTeamMember: Revisioned {}
