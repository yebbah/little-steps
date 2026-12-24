import Foundation
import Observation

/// Settings' logic for the display name and the week start: prefill, the week-start choices, and what each action
/// did. No view code, so it is unit-tested.
@MainActor
@Observable
final class SettingsModel {
    /// What an action did; the view turns it into a Status line.
    enum Outcome: Equatable {
        /// Nothing changed (an unchanged name or day, or a field error).
        case nothing
        case nameSaved
        case weekStartChanged(Weekday)
        case failed
    }

    /// Editing the name clears its field error.
    var name = "" {
        didSet { if name != oldValue { nameErrorKey = nil } }
    }
    private(set) var nameErrorKey: String?
    /// False when this phone has no Caregiver: the name section is hidden.
    private(set) var hasCaregiver = false
    /// The stored week start; nil when the stored value is unknown.
    private(set) var weekStart: Weekday?
    /// The week-start choices: Monday, Sunday, and the day stored when the screen opened if it is another one. Fixed
    /// until the screen goes away, so the stored day never disappears after a change.
    private(set) var weekStartDays: [Weekday] = [.monday, .sunday]

    @ObservationIgnored private let familyStore: FamilyStore
    @ObservationIgnored private var hasLoaded = false

    init(familyStore: FamilyStore) { self.familyStore = familyStore }

    /// Reads the current values once per screen; calling it again changes nothing.
    func load() {
        guard !hasLoaded else { return }
        hasLoaded = true
        let caregiver = familyStore.currentCaregiver
        hasCaregiver = caregiver != nil
        name = caregiver?.displayName ?? ""
        weekStart = familyStore.family?.weekStart
        if let stored = weekStart, !weekStartDays.contains(stored) { weekStartDays.append(stored) }
    }

    func saveName() -> Outcome {
        let result = DisplayName.validate(name)
        nameErrorKey = result.errorKey
        guard case .valid(let valid) = result else { return .nothing }
        do {
            let saved = try familyStore.setDisplayName(valid)
            name = valid
            return saved ? .nameSaved : .nothing
        } catch {
            return .failed
        }
    }

    /// Choosing the day already stored changes nothing; an unknown stored value is repaired by any choice.
    func chooseWeekStart(_ day: Weekday) -> Outcome {
        guard day != familyStore.family?.weekStart else { return .nothing }
        do {
            try familyStore.setWeekStart(day)
            weekStart = day
            return .weekStartChanged(day)
        } catch {
            return .failed
        }
    }
}
