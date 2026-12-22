import Foundation
import SwiftData

/// A person who cares for the child and uses the app. v1 has one per phone; code never assumes it (AD-2).
@Model
final class Caregiver {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var displayName: String = ""
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    init(id: UUID = UUID(), familyID: UUID, displayName: String, createdAt: Date) {
        self.id = id
        self.familyID = familyID
        self.displayName = displayName
        self.createdAt = createdAt
    }
}
