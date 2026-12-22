import Foundation
import SwiftData

/// A therapist or teacher; needs no name. Revisioned (spine AD-5).
@Model
final class CareTeamMember {
    var id: UUID = UUID()
    var familyID: UUID = UUID()
    var family: Family?
    var roleRaw: String = CareRole.default.rawValue
    var customRole: String = ""
    var discipline: String = ""
    var careSettingRaw: String = CareSetting.default.rawValue
    /// `""` = use the role.
    var displayLabel: String = ""
    var latestRevisionID: UUID?
    var createdAt: Date = Date(timeIntervalSince1970: 0)

    /// An unknown raw value reads as `nil`; the raw value is kept.
    var role: CareRole? {
        get { CareRole(rawValue: roleRaw) }
        set { if let newValue { roleRaw = newValue.rawValue } }
    }

    var careSetting: CareSetting? {
        get { CareSetting(rawValue: careSettingRaw) }
        set { if let newValue { careSettingRaw = newValue.rawValue } }
    }

    init(id: UUID = UUID(), familyID: UUID, createdAt: Date) {
        self.id = id
        self.familyID = familyID
        self.createdAt = createdAt
    }
}
