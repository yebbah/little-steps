import Foundation
import Observation
import SwiftData

enum StoreError: Error, Equatable {
    case familyExists
    case invalid(String)
    case noCaregiver
    case noFamily
}

/// Who made a change and when. Fixed once per outermost `perform`, so every record in one save agrees.
struct Attribution: Equatable, Sendable {
    let caregiverID: UUID
    let recordedAt: Date
}

/// The one write path (spine AD-4). Owns the main `ModelContext`, nesting, attribution and the single save.
/// Every Store shares one instance. Only the outermost `perform` saves, once; a throw at any depth rolls the
/// whole operation back, even if an outer body catches it.
@MainActor
@Observable
final class StoreContext {
    @ObservationIgnored let context: ModelContext
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let saveAction: () throws -> Void
    @ObservationIgnored private(set) var depth = 0
    @ObservationIgnored private var firstError: Error?
    @ObservationIgnored private var fixed: Attribution?

    /// `saveAction` replaces `context.save()`; tests use it to make a save fail.
    init(_ context: ModelContext, defaults: UserDefaults = .standard, now: @escaping () -> Date = { Date() },
         saveAction: (() throws -> Void)? = nil) {
        self.context = context
        self.defaults = defaults
        self.now = now
        self.saveAction = saveAction ?? { try context.save() }
        context.autosaveEnabled = false
    }

    /// The ID of this phone's Caregiver, kept in `UserDefaults`.
    var localCaregiverID: UUID? {
        get { defaults.string(forKey: Prefs.localCaregiverID).flatMap(UUID.init(uuidString:)) }
        set {
            if let newValue { defaults.set(newValue.uuidString, forKey: Prefs.localCaregiverID) }
            else { defaults.removeObject(forKey: Prefs.localCaregiverID) }
        }
    }

    /// Whether the consent cards were shown on this phone. A device flag with no Family data, so it can say
    /// "left without agreeing" before any Family exists.
    var consentCardsShown: Bool {
        get { defaults.bool(forKey: Prefs.consentCardsShown) }
        set { defaults.set(newValue, forKey: Prefs.consentCardsShown) }
    }

    /// The body must be synchronous and must not suspend (no `await`, no `Task`): `depth` and the attribution are
    /// shared state, so a suspended body would let another operation interleave.
    ///
    /// Runs `body` as one operation attributed to this phone's Caregiver. Throws `noCaregiver` if there is none.
    func perform<T>(_ body: (Attribution) throws -> T) throws -> T {
        try run(makeAttribution: {
            guard let id = localCaregiverID, caregiverExists(id) else { throw StoreError.noCaregiver }
            return Attribution(caregiverID: id, recordedAt: now())
        }, body)
    }

    /// Like `perform`, for the first Family only: no Caregiver exists yet, so the attribution carries a new ID
    /// for the Caregiver the body creates.
    func performBootstrap<T>(_ body: (Attribution) throws -> T) throws -> T {
        try run(makeAttribution: { Attribution(caregiverID: UUID(), recordedAt: now()) }, body)
    }

    /// Whether a `perform` is running; revision writes require it.
    var isPerforming: Bool { depth > 0 }

    /// Inserts one `AuditEvent` for `family`. Call inside `perform`.
    @discardableResult
    func audit(_ kind: AuditKind, subjectID: UUID?, family: Family, attribution: Attribution) -> AuditEvent {
        let event = AuditEvent(familyID: family.id, kind: kind, subjectID: subjectID,
                               caregiverID: attribution.caregiverID, at: attribution.recordedAt)
        context.insert(event)
        event.family = family
        return event
    }

    private func caregiverExists(_ id: UUID) -> Bool {
        ((try? context.fetch(FetchDescriptor<Caregiver>())) ?? []).contains { $0.id == id }
    }

    private func run<T>(makeAttribution: () throws -> Attribution, _ body: (Attribution) throws -> T) throws -> T {
        let outermost = depth == 0
        if outermost {
            fixed = try makeAttribution()
            firstError = nil
        }
        guard let attribution = fixed else { throw StoreError.noCaregiver }
        depth += 1
        let result: T
        do {
            result = try body(attribution)
        } catch {
            depth -= 1
            if firstError == nil { firstError = error }
            if outermost { try finishFailed() }
            throw error
        }
        depth -= 1
        if outermost {
            if firstError != nil { try finishFailed() }
            do { try saveAction() } catch {
                context.rollback()
                reset()
                throw error
            }
            reset()
        }
        return result
    }

    /// Rolls back and rethrows the first error. Only called by the outermost `perform`.
    private func finishFailed() throws {
        let error = firstError ?? StoreError.noCaregiver
        context.rollback()
        reset()
        throw error
    }

    private func reset() {
        fixed = nil
        firstError = nil
    }
}
