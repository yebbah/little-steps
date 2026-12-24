import Foundation

/// Keys of the caregiver's stored preferences (`UserDefaults` through `@AppStorage`).
enum Prefs {
    /// The appearance choice (`Theme.Appearance` raw value): `system` (default), `light` or `dark`.
    static let appearance = "appearance"

    /// The ID of this phone's Caregiver (a UUID string), kept on the device. Not synced or backed up as a preference.
    static let localCaregiverID = "localCaregiverID"

    /// Whether the consent cards have been shown on this phone (a device flag; no Family data).
    static let consentCardsShown = "consentCardsShown"
}
