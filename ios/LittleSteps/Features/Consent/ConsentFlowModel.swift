import Foundation
import Observation

/// The consent flow's logic: which step shows, and what "I agree" does. No view code, so it is unit-tested.
@MainActor
@Observable
final class ConsentFlowModel {
    enum Step: Equatable {
        /// Before `start()`: nothing shows yet.
        case pending
        case card(Int)
        case notGiven
    }

    static let cardCount = 3

    private(set) var step: Step = .pending
    /// Counts failed saves of "I agree"; the view posts the error line each time it grows.
    private(set) var failureCount = 0
    /// True once "I agree" succeeded (a held consent or a recorded one).
    private(set) var isAgreed = false

    @ObservationIgnored private let familyStore: FamilyStore
    @ObservationIgnored private let onHeld: (HeldConsent) -> Void
    @ObservationIgnored private let onRecorded: () -> Void

    /// `onHeld` receives the consent when there is no Family; `onRecorded` runs after `recordConsent` saved.
    init(familyStore: FamilyStore, onHeld: @escaping (HeldConsent) -> Void, onRecorded: @escaping () -> Void) {
        self.familyStore = familyStore
        self.onHeld = onHeld
        self.onRecorded = onRecorded
    }

    /// Decides the first step and, when the cards show for the first time, sets the device flag. The view calls it
    /// on appear; calling it again changes nothing.
    func start() {
        guard step == .pending else { return }
        if familyStore.store.consentCardsShown {
            step = .notGiven
        } else {
            step = .card(1)
            familyStore.store.consentCardsShown = true
        }
    }

    var card: Int? { if case .card(let n) = step { n } else { nil } }
    var canGoBack: Bool { (card ?? 1) > 1 }
    var canGoNext: Bool { (card ?? Self.cardCount) < Self.cardCount }
    var canAgree: Bool { card == Self.cardCount }

    func headingKey(card: Int) -> String { "consent.card\(card).title" }
    func bodyKey(card: Int) -> String { "consent.card\(card).body" }

    func next() {
        guard let n = card, n < Self.cardCount else { return }
        step = .card(n + 1)
    }

    func back() {
        guard let n = card, n > 1 else { return }
        step = .card(n - 1)
    }

    func readAgain() {
        guard step == .notGiven else { return }
        step = .card(1)
    }

    /// "I agree" on the last card. With no Family the consent is handed to `onHeld` and nothing is written; with
    /// a Family it is recorded through `FamilyStore`. A failed save, or a Family that cannot be read, leaves the
    /// flow on card 3 and counts a failure. A successful agree clears the device flag.
    func agree() {
        guard canAgree, !isAgreed else { return }
        switch familyStore.consentRead {
        case .unreadable:
            failureCount += 1
        case .noFamily:
            isAgreed = true
            familyStore.store.consentCardsShown = false
            onHeld(HeldConsent(version: Consent.currentVersion, agreedAt: familyStore.store.now()))
        case .version:
            do {
                try familyStore.recordConsent(version: Consent.currentVersion)
                isAgreed = true
                familyStore.store.consentCardsShown = false
                onRecorded()
            } catch {
                failureCount += 1
            }
        }
    }
}
