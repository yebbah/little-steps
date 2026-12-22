import Foundation
import SwiftData

/// A Status Vocabulary term: a Family default (`memberID` nil) or a Care Team Member's copy. Retire-only.
@Model
final class StatusVocabularyTerm {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var memberID: UUID?
    var label: String = ""
    var ordinal: Int = 0
    var retiredAt: Date?

    init(id: UUID = UUID(), familyID: UUID, memberID: UUID?, label: String, ordinal: Int) {
        self.id = id
        self.familyID = familyID
        self.memberID = memberID
        self.label = label
        self.ordinal = ordinal
    }
}
