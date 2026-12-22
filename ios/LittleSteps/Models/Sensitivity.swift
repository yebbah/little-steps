import Foundation
import SwiftData

/// Something the child is sensitive to. Its own record so the Restriction lookup can cite a stable ID (AD-8, AD-10).
@Model
final class Sensitivity {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var childProfileID: UUID = UUID()
    var profile: ChildProfile?
    var text: String = ""
    var avoid: Bool = false
    /// Position in the draft's list.
    var ordinal: Int = 0

    init(id: UUID = UUID(), familyID: UUID, childProfileID: UUID, text: String, avoid: Bool) {
        self.id = id
        self.familyID = familyID
        self.childProfileID = childProfileID
        self.text = text
        self.avoid = avoid
    }
}
