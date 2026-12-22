import Foundation
import SwiftData

/// The child's profile: a nickname and no real name or date of birth (FR-2). Revisioned (spine AD-5).
@Model
final class ChildProfile {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var nickname: String = ""
    /// Free text; `""` = none.
    var ageBand: String = ""
    var interests: [String] = []
    var materials: [String] = []
    var engagementNotes: String = ""
    var latestRevisionID: UUID?
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    @Relationship(deleteRule: .cascade, inverse: \Sensitivity.profile) var sensitivities: [Sensitivity] = []

    init(id: UUID = UUID(), familyID: UUID, nickname: String, createdAt: Date) {
        self.id = id
        self.familyID = familyID
        self.nickname = nickname
        self.createdAt = createdAt
    }
}
