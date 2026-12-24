import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct FamilyStoreTests {
    private static let now = Date(timeIntervalSince1970: 1_799_236_800) // Wed 2027-01-06 12:00 GMT
    private static let later = Date(timeIntervalSince1970: 1_799_755_200) // Tue 2027-01-12 12:00 GMT

    private final class Clock { var current = FamilyStoreTests.now }

    private func make(clock: Clock = Clock(), saveAction: (() throws -> Void)? = nil) -> (FamilyStore, StoreContext, ModelContainer) {
        let (store, container, _) = StoreContextTests.makeStore(now: { clock.current }, saveAction: saveAction)
        return (FamilyStore(store, timeZone: { TimeZone(identifier: "GMT")! }), store, container)
    }

    private final class CtxBox { var context: ModelContext? }

    /// A store whose saves really save and are counted.
    private func makeCounting(_ saves: @escaping () -> Void) -> (FamilyStore, StoreContext, ModelContainer) {
        let box = CtxBox()
        let made = make(saveAction: { saves(); try box.context?.save() })
        box.context = made.1.context
        return made
    }

    @Test func firstFamily() throws {
        let (familyStore, store, container) = make()
        let family = try familyStore.createFamily(displayName: "  Caregiver A ", consentVersion: "1")
        #expect(family.weekStart == .monday)
        #expect(family.consentedAt == Self.now)
        #expect(family.restrictionSetVersion == 0)
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<Family>()).count == 1)
        let caregivers = try fresh.fetch(FetchDescriptor<Caregiver>())
        #expect(caregivers.map(\.displayName) == ["Caregiver A"])
        let events = try fresh.fetch(FetchDescriptor<AuditEvent>())
        #expect(events.compactMap(\.kind).map(\.rawValue).sorted() == [AuditKind.consentGiven, .familyCreated].map(\.rawValue).sorted())
        let caregiver = try #require(caregivers.first)
        #expect(caregiver.familyID == family.id)
        for event in events {
            #expect(event.familyID == family.id && event.subjectID == family.id)
            #expect(event.caregiverID == caregiver.id && event.at == Self.now)
        }
        #expect(familyStore.currentCaregiver?.id == caregiver.id)
        #expect(store.localCaregiverID == caregivers.first?.id)
        // The Family defaults are seeded in the same save (Story 27.2).
        let levels = try fresh.fetch(FetchDescriptor<PromptLevel>()).sorted { $0.ordinal < $1.ordinal }
        #expect(levels.map(\.ordinal) == [0, 1, 2, 3, 4, 5] && levels.allSatisfy { $0.familyID == family.id })
        let terms = try fresh.fetch(FetchDescriptor<StatusVocabularyTerm>())
        #expect(terms.count == 4 && terms.allSatisfy { $0.memberID == nil && $0.familyID == family.id })
    }

    @Test func createFamilySavesOnce() throws {
        var saves = 0
        let (familyStore, _, _) = make(saveAction: { saves += 1 })
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        #expect(saves == 1)
    }

    @Test func aSecondFamilyIsRefused() throws {
        let (familyStore, _, container) = make()
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        #expect(throws: StoreError.familyExists) { try familyStore.createFamily(displayName: "Caregiver B", consentVersion: "1") }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Family>()).count == 1)
    }

    @Test func blankInputWritesNothing() throws {
        let (familyStore, store, container) = make()
        #expect(throws: StoreError.invalid("displayName")) { try familyStore.createFamily(displayName: "  ", consentVersion: "1") }
        #expect(throws: StoreError.invalid("consentVersion")) { try familyStore.createFamily(displayName: "Caregiver A", consentVersion: " \n") }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Family>()).isEmpty)
        #expect(store.localCaregiverID == nil)
    }

    @Test func aFailedSaveStoresNoCaregiverID() throws {
        let (familyStore, store, container) = make(saveAction: { throw StoreContextTests.Failure(tag: "save") })
        #expect(throws: StoreContextTests.Failure(tag: "save")) { try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1") }
        #expect(store.localCaregiverID == nil)
        #expect(try ModelContext(container).fetch(FetchDescriptor<Family>()).isEmpty)
        #expect(try store.context.fetch(FetchDescriptor<Family>()).isEmpty)
    }

    @Test func currentCaregiverIsFoundByIDNotByCount() throws {
        let (familyStore, store, _) = make()
        let family = try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        let mine = try #require(familyStore.currentCaregiver)
        let other = Caregiver(familyID: family.id, displayName: "Caregiver B", createdAt: Self.now)
        store.context.insert(other)
        other.family = family
        try store.context.save()
        #expect(familyStore.currentCaregiver?.id == mine.id)
        #expect(familyStore.currentCaregiver?.displayName == "Caregiver A")
    }

    @Test func deletingTheFamilyLeavesNoOrphans() throws {
        let (familyStore, store, container) = make()
        let family = try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        try familyStore.setWeekStart(.sunday)
        store.context.delete(family)
        try store.context.save()
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<Family>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<Caregiver>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<AuditEvent>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<PromptLevel>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<StatusVocabularyTerm>()).isEmpty)
    }

    @Test func weekStartChangeSetsAPendingRuleAndAudits() throws {
        let (familyStore, _, container) = make()
        let family = try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        try familyStore.setWeekStart(.monday) // unchanged: a no-op
        #expect(try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).count == 2)
        try familyStore.setWeekStart(.sunday)
        #expect(family.weekStart == .sunday)
        #expect(family.previousWeekStart == .monday)
        #expect(family.weekStartEffectiveFrom == "2027-01-11")
        let calendar = familyStore.calendar
        #expect(calendar.weekStart == .sunday && calendar.previousWeekStart == .monday)
        #expect(calendar.effectiveFrom?.isoString == "2027-01-11")
        let fresh = ModelContext(container)
        let events = try fresh.fetch(FetchDescriptor<AuditEvent>())
        #expect(events.compactMap(\.kind).sorted { $0.rawValue < $1.rawValue } == [.consentGiven, .familyCreated, .weekStartChanged])
        let caregiver = try #require(try fresh.fetch(FetchDescriptor<Caregiver>()).first)
        for event in events {
            #expect(event.familyID == family.id && event.subjectID == family.id)
            #expect(event.caregiverID == caregiver.id && event.at == Self.now)
        }
        // A second change before the effective date replaces only the pending rule.
        try familyStore.setWeekStart(.saturday)
        #expect(family.weekStart == .saturday)
        #expect(family.previousWeekStart == .monday)
        #expect(family.weekStartEffectiveFrom == "2027-01-11")
        // Going back to the old rule cancels the pending change.
        try familyStore.setWeekStart(.monday)
        #expect(family.previousWeekStartRaw.isEmpty && family.weekStartEffectiveFrom.isEmpty)
    }

    @Test func aChangeAfterTheEffectiveDateStartsANewTransition() throws {
        let clock = Clock()
        let (familyStore, _, _) = make(clock: clock)
        let family = try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        try familyStore.setWeekStart(.sunday)
        #expect(family.weekStartEffectiveFrom == "2027-01-11")
        clock.current = Self.later // Tue 2027-01-12, past the effective date
        try familyStore.setWeekStart(.friday)
        #expect(family.previousWeekStart == .sunday)
        #expect(family.weekStart == .friday)
        // The week containing Tue 2027-01-12 is the transition week 01-11...01-16 (Sunday rule); the old
        // rule's current week (Sunday 01-10...01-16) ends 01-16, so the change starts 01-17.
        #expect(family.weekStartEffectiveFrom == "2027-01-17")
    }

    @Test func settingAnyDayRepairsAnUnknownStoredValue() throws {
        let (familyStore, _, _) = make()
        let family = try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        family.weekStartRaw = "someday"
        try familyStore.setWeekStart(.monday)
        #expect(family.weekStart == .monday)
    }

    @Test func weekStartWithoutAFamilyThrowsNoFamily() {
        let (familyStore, _, _) = make()
        #expect(throws: StoreError.noFamily) { try familyStore.setWeekStart(.sunday) }
    }

    @Test func anUnknownRawEnumReadsAsNilAndIsKept() {
        let family = Family(consentVersion: "1", consentedAt: Self.now, createdAt: Self.now)
        family.weekStartRaw = "someday"
        #expect(family.weekStart == nil)
        #expect(family.weekStartRaw == "someday")
        let event = AuditEvent(familyID: family.id, kind: .familyCreated, subjectID: nil, caregiverID: UUID(), at: Self.now)
        event.kindRaw = "future"
        #expect(event.kind == nil && event.kindRaw == "future")
    }

    // MARK: Story 3.2

    @Test func createWithHeldConsentWritesBothEventsInOneSave() throws {
        var saves = 0
        let (familyStore, store, container) = makeCounting { saves += 1 }
        let agreed = Date(timeIntervalSince1970: 1_799_000_000)
        let family = try familyStore.createFamily(displayName: "  Sam  ", consent: HeldConsent(version: "1", agreedAt: agreed))
        #expect(saves == 1)
        #expect(family.weekStart == .monday && family.consentVersion == "1" && family.consentedAt == agreed)
        let fresh = ModelContext(container)
        let caregivers = try fresh.fetch(FetchDescriptor<Caregiver>())
        #expect(caregivers.map(\.displayName) == ["Sam"])
        #expect(store.localCaregiverID == caregivers.first?.id)
        let events = try fresh.fetch(FetchDescriptor<AuditEvent>())
        let order = events.map { ($0.kind?.rawValue ?? "") }
        #expect(Set(order) == ["consentGiven", "familyCreated"] && events.count == 2)
        #expect(familyStore.consentGate() == .tabs)
    }

    @Test func createWithHeldConsentRollsBackOnAFailedSave() throws {
        let (familyStore, store, container) = make(saveAction: { throw StoreError.invalid("save") })
        #expect(throws: (any Error).self) {
            try familyStore.createFamily(displayName: "Sam", consent: HeldConsent(version: "1", agreedAt: Self.now))
        }
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<Family>()).isEmpty && fresh.fetch(FetchDescriptor<Caregiver>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<AuditEvent>()).isEmpty)
        #expect(store.localCaregiverID == nil)
    }

    @Test func createWithHeldConsentRefusesASecondFamilyAndBadInput() throws {
        let (familyStore, _, container) = make()
        let held = HeldConsent(version: "1", agreedAt: Self.now)
        #expect(throws: StoreError.invalid("displayName")) { try familyStore.createFamily(displayName: " ", consent: held) }
        #expect(throws: StoreError.invalid("consentVersion")) {
            try familyStore.createFamily(displayName: "Sam", consent: HeldConsent(version: " ", agreedAt: Self.now))
        }
        try familyStore.createFamily(displayName: "Sam", consent: held)
        #expect(throws: StoreError.familyExists) { try familyStore.createFamily(displayName: "Alex", consent: held) }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Family>()).count == 1)
    }

    @Test func renameUpdatesInPlaceAndAttributionsFollow() throws {
        var saves = 0
        let (familyStore, _, container) = makeCounting { saves += 1 }
        let family = try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        let caregiverID = try #require(familyStore.currentCaregiver?.id)
        saves = 0
        try familyStore.setDisplayName("  Alex ")
        #expect(saves == 1)
        let fresh = ModelContext(container)
        let caregivers = try fresh.fetch(FetchDescriptor<Caregiver>())
        #expect(caregivers.count == 1 && caregivers[0].displayName == "Alex" && caregivers[0].id == caregiverID)
        let changed = try fresh.fetch(FetchDescriptor<AuditEvent>()).filter { $0.kind == .displayNameChanged }
        #expect(changed.count == 1 && changed[0].caregiverID == caregiverID && changed[0].familyID == family.id)
        // An older event resolves to the new name through the Caregiver ID.
        let older = try #require(try fresh.fetch(FetchDescriptor<AuditEvent>()).first { $0.kind == .familyCreated })
        #expect(caregivers.first { $0.id == older.caregiverID }?.displayName == "Alex")
    }

    @Test func renameToTheSameNameSavesNothing() throws {
        var saves = 0
        let (familyStore, _, container) = makeCounting { saves += 1 }
        try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        saves = 0
        let before = try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).count
        try familyStore.setDisplayName(" Sam ")
        #expect(saves == 0)
        #expect(try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).count == before)
    }

    @Test func renameRefusesBadNamesAndNoFamily() throws {
        let (familyStore, _, container) = make()
        #expect(throws: StoreError.noFamily) { try familyStore.setDisplayName("Alex") }
        try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        #expect(throws: StoreError.invalid("displayName")) { try familyStore.setDisplayName("   ") }
        #expect(throws: StoreError.invalid("displayName")) { try familyStore.setDisplayName(String(repeating: "a", count: 41)) }
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<Caregiver>()).map(\.displayName) == ["Sam"])
        #expect(try fresh.fetch(FetchDescriptor<AuditEvent>()).allSatisfy { $0.kind != .displayNameChanged })
    }

    @Test func displayNameValidation() {
        #expect(DisplayName.validate("  Sam  ") == .valid("Sam"))
        #expect(DisplayName.validate("   ") == .empty && DisplayName.validate("") == .empty)
        #expect(DisplayName.validate(String(repeating: "a", count: 40)) == .valid(String(repeating: "a", count: 40)))
        #expect(DisplayName.validate(String(repeating: "a", count: 41)) == .tooLong)
        #expect(DisplayName.validate(" " + String(repeating: "a", count: 40) + " ") != .tooLong, "trimmed first")
        #expect(DisplayName.Result.empty.errorKey == "name.error.empty" && DisplayName.Result.tooLong.errorKey == "name.error.tooLong")
        #expect(Copy.string("name.error.empty") == "Add a name to continue.")
        #expect(Copy.string("name.error.tooLong") == "Use 40 characters or fewer.")
    }

    @Test func theStoreEnforcesTheNameAndConsentRules() throws {
        let (familyStore, _, container) = make()
        let long = String(repeating: "a", count: 41)
        #expect(throws: StoreError.invalid("displayName")) { try familyStore.createFamily(displayName: long, consentVersion: "1") }
        #expect(throws: StoreError.invalid("displayName")) {
            try familyStore.createFamily(displayName: long, consent: HeldConsent(version: "1", agreedAt: Self.now))
        }
        #expect(throws: StoreError.invalid("consentVersion")) {
            try familyStore.createFamily(displayName: "Sam", consent: HeldConsent(version: "0", agreedAt: Self.now))
        }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Family>()).isEmpty)
    }

    @Test func namesAreNormalised() {
        #expect(DisplayName.validate("Mary\n  Ann") == .valid("Mary Ann"))
        #expect(DisplayName.validate("\n\t ") == .empty)
        #expect(DisplayName.validate("\u{200B}\u{200B}") == .empty)
        #expect(DisplayName.validate("Sa\u{200B}m") == .valid("Sam"))
    }

    @Test func aFailedRenameChangesNothing() throws {
        var failing = false
        let box = CtxBox()
        let made = make(saveAction: { if failing { throw StoreError.invalid("save") }; try box.context?.save() })
        box.context = made.1.context
        let (familyStore, _, container) = made
        try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        failing = true
        #expect(throws: (any Error).self) { try familyStore.setDisplayName("Alex") }
        #expect(familyStore.currentCaregiver?.displayName == "Sam", "the in-memory name is rolled back")
        #expect(try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).allSatisfy { $0.kind != .displayNameChanged })
        #expect(try ModelContext(container).fetch(FetchDescriptor<Caregiver>()).map(\.displayName) == ["Sam"])
    }

    @Test func setDisplayNameReportsWhetherItSaved() throws {
        let (familyStore, _, _) = make()
        try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        #expect(try familyStore.setDisplayName("Sam") == false)
        #expect(try familyStore.setDisplayName("Alex") == true)
    }
}
