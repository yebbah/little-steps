import Foundation
import SwiftData

/// A Care Team Member's own wording for a Prompt Level.
@Model
final class PromptLevelMapping {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var memberID: UUID = UUID()
    var levelID: UUID = UUID()
    /// `""` = the level's label.
    var label: String = ""

    init(id: UUID = UUID(), familyID: UUID, memberID: UUID, levelID: UUID, label: String = "") {
        self.id = id
        self.familyID = familyID
        self.memberID = memberID
        self.levelID = levelID
        self.label = label
    }
}
