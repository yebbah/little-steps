import Foundation
import Observation

/// The Family step's logic: validates the name and creates the Family with the held consent. No view code, so
/// it is unit-tested.
@MainActor
@Observable
final class FamilyStepModel {
    /// Editing the name clears its field error.
    var name = "" {
        didSet { if name != oldValue { errorKey = nil } }
    }
    /// The catalog key of the field error, nil when none shows.
    private(set) var errorKey: String?
    /// Counts failed creates; the view posts the error line each time it grows.
    private(set) var failureCount = 0
    /// True once the Family was created.
    private(set) var isCreated = false

    @ObservationIgnored private let familyStore: FamilyStore
    @ObservationIgnored private let held: HeldConsent
    @ObservationIgnored private let onCreated: () -> Void

    /// `onCreated` runs after the Family was saved, or found to exist already (the route is decided again).
    init(familyStore: FamilyStore, held: HeldConsent, onCreated: @escaping () -> Void) {
        self.familyStore = familyStore
        self.held = held
        self.onCreated = onCreated
    }

    /// "Continue": a bad name shows its field error and saves nothing; a failed save keeps the step and counts a
    /// failure.
    func submit() {
        guard !isCreated else { return }
        let result = DisplayName.validate(name)
        errorKey = result.errorKey
        guard case .valid(let valid) = result else { return }
        do {
            try familyStore.createFamily(displayName: valid, consent: held)
            isCreated = true
            onCreated()
        } catch StoreError.familyExists {
            // A Family is already here: decide the route again instead of stranding the step.
            isCreated = true
            onCreated()
        } catch {
            failureCount += 1
        }
    }
}
