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
        #expect(events.map(\.kind) == [.familyCreated])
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
        #expect(try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).count == 1)
        try familyStore.setWeekStart(.sunday)
        #expect(family.weekStart == .sunday)
        #expect(family.previousWeekStart == .monday)
        #expect(family.weekStartEffectiveFrom == "2027-01-11")
        let calendar = familyStore.calendar
        #expect(calendar.weekStart == .sunday && calendar.previousWeekStart == .monday)
        #expect(calendar.effectiveFrom?.isoString == "2027-01-11")
        let fresh = ModelContext(container)
        let events = try fresh.fetch(FetchDescriptor<AuditEvent>())
        #expect(events.compactMap(\.kind).sorted { $0.rawValue < $1.rawValue } == [.familyCreated, .weekStartChanged])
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
}
