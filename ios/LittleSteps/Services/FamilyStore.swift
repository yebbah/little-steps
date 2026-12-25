import Foundation
import Observation
import SwiftData

/// The Store for the Family root (spine AD-2, AD-4). First launch and consent call `createFamily`.
@MainActor
@Observable
final class FamilyStore {
    @ObservationIgnored let store: StoreContext
    @ObservationIgnored private let timeZone: () -> TimeZone
    @ObservationIgnored private let careTeam: CareTeamStore

    init(_ store: StoreContext, timeZone: @escaping () -> TimeZone = { .current }) {
        self.store = store
        self.careTeam = CareTeamStore(store)
        self.timeZone = timeZone
        self.fetchFamilies = { try store.context.fetch(FetchDescriptor<Family>()) }
    }

    /// Reads the Families. Tests replace it to make the read fail.
    @ObservationIgnored var fetchFamilies: () throws -> [Family] = { [] }

    /// The one Family, if it exists.
    var family: Family? { try? fetchFamilies().first }

    /// What the store says about consent: no Family, the Family's version, or that it cannot be read.
    var consentRead: ConsentRead {
        do {
            guard let family = try fetchFamilies().first else { return .noFamily }
            return .version(family.consentVersion)
        } catch {
            return .unreadable
        }
    }

    /// The launch gate's decision, read from the store now. `held` is the consent given this launch, if any.
    func consentGate(held: HeldConsent? = nil) -> ConsentGate { ConsentGate.decide(consentRead, held: held) }

    /// This phone's Caregiver, found by the ID kept on the device. Other Caregivers may exist.
    var currentCaregiver: Caregiver? {
        guard let id = store.localCaregiverID else { return nil }
        return (try? store.context.fetch(FetchDescriptor<Caregiver>()))?.first { $0.id == id }
    }

    /// The calendar of the Family's week rule (the default Monday rule before a Family exists).
    var calendar: FamilyCalendar {
        guard let family else { return FamilyCalendar() }
        return FamilyCalendar(weekStart: family.weekStart ?? .default,
                              previousWeekStart: family.previousWeekStart,
                              effectiveFrom: LocalDate(iso: family.weekStartEffectiveFrom))
    }

    /// Creates the one Family and its Caregiver in one save, then remembers the Caregiver on this phone.
    /// The consent is the current time with `consentVersion`.
    @discardableResult
    func createFamily(displayName: String, consentVersion: String) throws -> Family {
        let consent = consentVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !consent.isEmpty else { throw StoreError.invalid("consentVersion") }
        return try create(displayName: displayName, consentVersion: consent, consentedAt: nil)
    }

    /// Creates the one Family and its Caregiver in one save with the consent held from the cards: the Family
    /// takes its version and time. Writes `consentGiven`, then `familyCreated`.
    @discardableResult
    func createFamily(displayName: String, consent: HeldConsent) throws -> Family {
        guard Consent.isCurrent(consent.version) else { throw StoreError.invalid("consentVersion") }
        return try create(displayName: displayName, consentVersion: consent.version, consentedAt: consent.agreedAt)
    }

    private func create(displayName: String, consentVersion: String, consentedAt: Date?) throws -> Family {
        guard case .valid(let name) = DisplayName.validate(displayName) else { throw StoreError.invalid("displayName") }
        var caregiverID = UUID()
        let created = try store.performBootstrap { attribution -> Family in
            guard try store.context.fetch(FetchDescriptor<Family>()).isEmpty else { throw StoreError.familyExists }
            caregiverID = attribution.caregiverID
            let family = Family(consentVersion: consentVersion, consentedAt: consentedAt ?? attribution.recordedAt,
                                createdAt: attribution.recordedAt)
            store.context.insert(family)
            let caregiver = Caregiver(id: attribution.caregiverID, familyID: family.id, displayName: name, createdAt: attribution.recordedAt)
            store.context.insert(caregiver)
            caregiver.family = family
            store.audit(.consentGiven, subjectID: family.id, family: family, attribution: attribution)
            store.audit(.familyCreated, subjectID: family.id, family: family, attribution: attribution)
            try careTeam.seedFamilyDefaults(for: family, attribution: attribution)
            return family
        }
        store.localCaregiverID = caregiverID
        return created
    }

    /// Changes this phone's Caregiver's display name in place, in one save, with a `displayNameChanged` event.
    /// An unchanged name saves nothing. Records keep the Caregiver's ID, so every attribution shows the new name.
    /// Returns whether it saved: false when the name is unchanged.
    @discardableResult
    func setDisplayName(_ newValue: String) throws -> Bool {
        guard family != nil else { throw StoreError.noFamily }
        guard case .valid(let name) = DisplayName.validate(newValue) else { throw StoreError.invalid("displayName") }
        guard let caregiver = currentCaregiver, let family else { throw StoreError.noCaregiver }
        guard caregiver.displayName != name else { return false }
        try store.perform { attribution in
            caregiver.displayName = name
            store.audit(.displayNameChanged, subjectID: caregiver.id, family: family, attribution: attribution)
        }
        return true
    }

    /// Whether a Family exists and its consent version is not the current one: the cards show again.
    var needsConsent: Bool {
        if case .version(let version) = consentRead { return !Consent.isCurrent(version) }
        return false
    }

    /// Records a new consent version and time on the Family, with a `consentGiven` event, in one save.
    /// Recording the version already current saves nothing.
    func recordConsent(version: String) throws {
        let consent = version.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let family else { throw StoreError.noFamily }
        guard !consent.isEmpty else { throw StoreError.invalid("consentVersion") }
        guard family.consentVersion != consent else { return }
        try store.perform { attribution in
            family.consentVersion = consent
            family.consentedAt = attribution.recordedAt
            store.audit(.consentGiven, subjectID: family.id, family: family, attribution: attribution)
        }
    }

    /// Changes the first day of the week. It takes effect the day after the current week ends. A second change
    /// before then replaces only the pending rule.
    func setWeekStart(_ newValue: Weekday) throws {
        guard let family else { throw StoreError.noFamily }
        try store.perform { attribution in
            // An unknown stored value (nil) is never equal, so setting any day repairs it.
            guard newValue != family.weekStart else { return }
            let current = family.weekStart ?? .default
            let today = FamilyCalendar().day(of: store.now(), timeZoneID: timeZone().identifier)
            let pending = LocalDate(iso: family.weekStartEffectiveFrom).map { today < $0 } ?? false
            if pending {
                if newValue == family.previousWeekStart {
                    family.previousWeekStartRaw = ""
                    family.weekStartEffectiveFrom = ""
                }
            } else {
                family.previousWeekStartRaw = current.rawValue
                family.weekStartEffectiveFrom = FamilyCalendar.effectiveFrom(changingOn: today, old: current).isoString
            }
            family.weekStart = newValue
            store.audit(.weekStartChanged, subjectID: family.id, family: family, attribution: attribution)
        }
    }
}
