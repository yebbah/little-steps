import Foundation
import SwiftData

/// One of the Family's Prompt Levels. Retire-only: `retiredAt` hides it from new choices.
@Model
final class PromptLevel {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var label: String = ""
    var ordinal: Int = 0
    var retiredAt: Date?

    init(id: UUID = UUID(), familyID: UUID, label: String, ordinal: Int) {
        self.id = id
        self.familyID = familyID
        self.label = label
        self.ordinal = ordinal
    }
}
