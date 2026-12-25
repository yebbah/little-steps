import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct ConsentTests {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func make() -> (FamilyStore, StoreContext, ModelContainer, UserDefaults) {
        let (store, container, defaults) = StoreContextTests.makeStore(now: { Self.now })
        return (FamilyStore(store), store, container, defaults)
    }

    /// A Family whose consent version is "0", as an older app left it.
    @discardableResult
    private func oldFamily(_ familyStore: FamilyStore) throws -> Family {
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "0")
    }

    private final class Box { var context: ModelContext? }

    /// A store whose saves really save, until `failing` is set.
    private func makeFailable(_ failing: @escaping () -> Bool) -> (StoreContext, ModelContainer) {
        let box = Box()
        let (store, container, _) = StoreContextTests.makeStore(now: { Self.now }, saveAction: {
            if failing() { throw StoreError.invalid("save") }
            try box.context?.save()
        })
        box.context = store.context
        return (store, container)
    }

    private func model(_ familyStore: FamilyStore, held: @escaping (HeldConsent) -> Void = { _ in },
                       recorded: @escaping () -> Void = {}) -> ConsentFlowModel {
        let model = ConsentFlowModel(familyStore: familyStore, onHeld: held, onRecorded: recorded)
        model.start()
        return model
    }

    private func count<T: PersistentModel>(_ type: T.Type, _ container: ModelContainer) throws -> Int {
        try ModelContext(container).fetch(FetchDescriptor<T>()).count
    }

    // MARK: Version

    @Test func theCurrentVersionIsOne() {
        #expect(Consent.currentVersion == "1")
        #expect(Consent.isCurrent("1"))
        #expect(!Consent.isCurrent("0") && !Consent.isCurrent("") && !Consent.isCurrent("2") && !Consent.isCurrent(" 1"))
    }

    // MARK: Flow model

    @Test func firstShowStartsAtCardOneAndSetsTheFlag() {
        let (familyStore, store, _, _) = make()
        #expect(store.consentCardsShown == false)
        let model = ConsentFlowModel(familyStore: familyStore, onHeld: { _ in }, onRecorded: {})
        #expect(model.step == .pending && store.consentCardsShown == false, "nothing is written before start()")
        model.start()
        #expect(model.step == .card(1))
        #expect(store.consentCardsShown)
        model.next()
        model.start()
        #expect(model.step == .card(2), "start() is idempotent")
    }

    @Test func navigation() {
        let (familyStore, _, _, _) = make()
        let model = model(familyStore)
        #expect(model.canGoNext && !model.canGoBack && !model.canAgree)
        model.back()
        #expect(model.step == .card(1))
        model.next()
        #expect(model.step == .card(2) && model.canGoNext && model.canGoBack && !model.canAgree)
        model.back()
        #expect(model.step == .card(1))
        model.next(); model.next()
        #expect(model.step == .card(3) && !model.canGoNext && model.canGoBack && model.canAgree)
        model.next()
        #expect(model.step == .card(3))
    }

    @Test func agreeIsOnlyPossibleOnCardThree() {
        let (familyStore, _, _, _) = make()
        var held: [HeldConsent] = []
        let model = model(familyStore, held: { held.append($0) })
        model.agree()
        model.next()
        model.agree()
        #expect(held.isEmpty && !model.isAgreed)
    }

    @Test func leftWithoutAgreeingStartsAtNotGivenAndReadsAgain() {
        let (familyStore, store, container, _) = make()
        store.consentCardsShown = true
        let model = model(familyStore)
        #expect(model.step == .notGiven)
        #expect(!model.canGoNext && !model.canGoBack && !model.canAgree)
        model.next(); model.agree()
        #expect(model.step == .notGiven)
        model.readAgain()
        #expect(model.step == .card(1))
        #expect((try? count(Family.self, container)) == 0)
    }

    @Test func theFlagIsTheOnlyKeyWrittenToTheDefaults() throws {
        let suite = "test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let container = LittleStepsApp.makeContainer(inMemory: true)
        StoreContextTests.keptContainers.append(container)
        let familyStore = FamilyStore(StoreContext(container.mainContext, defaults: defaults, now: { Self.now }))
        var held: [HeldConsent] = []
        let flow = model(familyStore, held: { held.append($0) })
        #expect(Set((defaults.persistentDomain(forName: suite) ?? [:]).keys) == [Prefs.consentCardsShown])
        flow.next(); flow.next(); flow.agree()
        #expect(held.count == 1)
        // Only the flag key was ever written (now false), and nothing about a Family is in the defaults.
        #expect(Set((defaults.persistentDomain(forName: suite) ?? [:]).keys) == [Prefs.consentCardsShown])
        #expect(defaults.bool(forKey: Prefs.consentCardsShown) == false)
    }

    @Test func agreeClearsTheFlag() throws {
        let (familyStore, store, _, _) = make()
        let held = model(familyStore)
        #expect(store.consentCardsShown)
        held.next(); held.next(); held.agree()
        #expect(held.isAgreed && !store.consentCardsShown)

        let (second, secondStore, _, _) = make()
        try oldFamily(second)
        let recorded = model(second)
        #expect(secondStore.consentCardsShown)
        recorded.next(); recorded.next(); recorded.agree()
        #expect(recorded.isAgreed && !secondStore.consentCardsShown)
    }

    @Test func aFailedAgreeKeepsTheFlag() throws {
        let (familyStore, store, _, _) = make()
        familyStore.fetchFamilies = { throw StoreError.invalid("read") }
        let flow = model(familyStore)
        flow.next(); flow.next(); flow.agree()
        #expect(!flow.isAgreed && store.consentCardsShown)
    }

    @Test func anOldFamilyWithTheFlagAlreadySetStartsAtCardOneAfterAnAgree() throws {
        // The first agreement cleared the flag; a later new version starts at card 1, not "Consent not given".
        let (familyStore, store, _, _) = make()
        let first = model(familyStore)
        first.next(); first.next(); first.agree()
        try oldFamily(familyStore)
        #expect(!store.consentCardsShown)
        #expect(model(familyStore).step == .card(1))
    }

    @Test func anUnreadableFamilyIsNeverHeldAndCountsAFailure() throws {
        let (familyStore, _, _, _) = make()
        familyStore.fetchFamilies = { throw StoreError.invalid("read") }
        var held: [HeldConsent] = []
        let flow = model(familyStore, held: { held.append($0) })
        flow.next(); flow.next(); flow.agree()
        #expect(held.isEmpty && flow.failureCount == 1 && flow.step == .card(3) && !flow.isAgreed)
    }

    // MARK: Gate

    @Test func theGateDecision() {
        let held = HeldConsent(version: "1", agreedAt: Self.now)
        #expect(ConsentGate.decide(.noFamily, held: nil) == .consent)
        #expect(ConsentGate.decide(.noFamily, held: held) == .familyStep)
        #expect(ConsentGate.decide(.version("0"), held: nil) == .consent)
        #expect(ConsentGate.decide(.version("0"), held: held) == .consent)
        #expect(ConsentGate.decide(.version(""), held: nil) == .consent)
        #expect(ConsentGate.decide(.version("1"), held: nil) == .tabs)
        #expect(ConsentGate.decide(.version("1"), held: held) == .tabs)
        #expect(ConsentGate.decide(.unreadable, held: nil) == .consent)
        #expect(ConsentGate.decide(.unreadable, held: held) == .consent, "whatever is held")
    }

    @Test func theGateReadsTheStore() throws {
        let (familyStore, _, _, _) = make()
        let held = HeldConsent(version: "1", agreedAt: Self.now)
        #expect(familyStore.consentGate() == .consent, "a fresh install starts at the cards")
        #expect(familyStore.consentGate(held: held) == .familyStep)
        try oldFamily(familyStore)
        #expect(familyStore.consentGate() == .consent)
        familyStore.fetchFamilies = { throw StoreError.invalid("read") }
        #expect(familyStore.consentGate(held: held) == .consent, "fail closed")
        familyStore.fetchFamilies = { try familyStore.store.context.fetch(FetchDescriptor<Family>()) }
        try familyStore.recordConsent(version: Consent.currentVersion)
        #expect(familyStore.consentGate() == .tabs)
    }

    @Test func agreeingWithNoFamilyHoldsTheConsentAndWritesNothing() throws {
        let (familyStore, store, container, _) = make()
        var held: [HeldConsent] = []
        let model = model(familyStore, held: { held.append($0) })
        model.next(); model.next()
        model.agree()
        #expect(held == [HeldConsent(version: "1", agreedAt: Self.now)])
        #expect(model.isAgreed)
        #expect(try count(Family.self, container) == 0)
        #expect(try count(AuditEvent.self, container) == 0)
        #expect(try count(Caregiver.self, container) == 0)
        #expect(store.localCaregiverID == nil)
        model.agree()
        #expect(held.count == 1, "a second tap holds nothing more")
    }

    @Test func agreeingWithAnOldFamilyRecordsTheConsent() throws {
        let (familyStore, _, container, _) = make()
        let family = try oldFamily(familyStore)
        #expect(familyStore.needsConsent)
        var recorded = 0
        let model = model(familyStore, recorded: { recorded += 1 })
        model.next(); model.next()
        model.agree()
        #expect(recorded == 1 && model.isAgreed && model.failureCount == 0)
        #expect(!familyStore.needsConsent)
        let fresh = try #require(try ModelContext(container).fetch(FetchDescriptor<Family>()).first)
        #expect(fresh.id == family.id && fresh.consentVersion == "1" && fresh.consentedAt == Self.now)
    }

    @Test func aFailedRecordKeepsTheFlowOnCardThree() throws {
        var failing = false
        let (store, container) = makeFailable { failing }
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "0")
        failing = true
        var recorded = 0
        let model = model(familyStore, recorded: { recorded += 1 })
        model.next(); model.next()
        model.agree()
        #expect(model.step == .card(3) && model.failureCount == 1 && !model.isAgreed && recorded == 0)
        #expect(familyStore.needsConsent)
        let events = try ModelContext(container).fetch(FetchDescriptor<AuditEvent>())
        #expect(events.filter { $0.kind == .consentGiven }.count == 1, "only the one createFamily wrote")
        failing = false
        model.agree()
        #expect(model.isAgreed && recorded == 1 && !familyStore.needsConsent)
    }

    @Test func cardKeysExistInTheCatalogAndCopyResolvesThem() throws {
        let (familyStore, _, _, _) = make()
        let model = model(familyStore)
        for n in 1...3 {
            #expect(!Copy.string(model.headingKey(card: n)).hasPrefix("["))
            #expect(!Copy.string(model.bodyKey(card: n)).hasPrefix("["))
            #expect(Copy.string("consent.progress", n, 3) == "\(n) of 3")
        }
    }

    // MARK: FamilyStore

    @Test func needsConsent() throws {
        let (familyStore, _, _, _) = make()
        #expect(!familyStore.needsConsent, "no Family: first launch is not a re-consent")
        let family = try oldFamily(familyStore)
        #expect(familyStore.needsConsent)
        for version in ["", "2", "1 "] {
            family.consentVersion = version
            #expect(familyStore.needsConsent, "\(version)")
        }
        family.consentVersion = "1"
        #expect(!familyStore.needsConsent)
    }

    @Test func recordConsentChangesOnlyTheConsent() throws {
        let (familyStore, _, container, _) = make()
        let family = try oldFamily(familyStore)
        let before = (family.id, family.createdAt, family.weekStartRaw, family.restrictionSetVersion)
        let levelsBefore = try count(PromptLevel.self, container)
        let eventsBefore = try count(AuditEvent.self, container)
        try familyStore.recordConsent(version: " 1 ")
        let fresh = ModelContext(container)
        let saved = try #require(try fresh.fetch(FetchDescriptor<Family>()).first)
        #expect(saved.consentVersion == "1" && saved.consentedAt == Self.now)
        #expect((saved.id, saved.createdAt, saved.weekStartRaw, saved.restrictionSetVersion) == before)
        #expect(try count(PromptLevel.self, container) == levelsBefore)
        let events = try fresh.fetch(FetchDescriptor<AuditEvent>()).filter { $0.kind == .consentGiven }
        #expect(try count(AuditEvent.self, container) == eventsBefore + 1 && events.count == 2)
        let event = try #require(events.first)
        #expect(event.familyID == saved.id && event.subjectID == saved.id && event.at == Self.now)
        #expect(event.caregiverID == familyStore.currentCaregiver?.id)
    }

    @Test func recordConsentSavesOnce() throws {
        var saves = 0
        let (store, _, _) = StoreContextTests.makeStore(saveAction: { saves += 1 })
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "0")
        saves = 0
        try familyStore.recordConsent(version: "1")
        #expect(saves == 1)
    }

    @Test func recordingTheCurrentVersionSavesNothing() throws {
        var saves = 0
        let (store, container, _) = StoreContextTests.makeStore(saveAction: { saves += 1 })
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        saves = 0
        let events = try count(AuditEvent.self, container)
        try familyStore.recordConsent(version: "1")
        #expect(saves == 0)
        #expect(try count(AuditEvent.self, container) == events)
    }

    @Test func recordConsentWithNoFamilyThrows() throws {
        var saves = 0
        let (store, container, _) = StoreContextTests.makeStore(saveAction: { saves += 1 })
        #expect(throws: StoreError.noFamily) { try FamilyStore(store).recordConsent(version: "1") }
        #expect(saves == 0)
        #expect(try count(Family.self, container) == 0)
    }

    @Test func recordConsentWithAnEmptyVersionThrows() throws {
        let (familyStore, _, container, _) = make()
        try oldFamily(familyStore)
        #expect(throws: StoreError.invalid("consentVersion")) { try familyStore.recordConsent(version: "  ") }
        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Family>()).first)
        #expect(saved.consentVersion == "0")
    }

    @Test func aThrowingSaveRollsTheConsentBack() throws {
        var failing = false
        let (store, container) = makeFailable { failing }
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "0")
        failing = true
        #expect(throws: (any Error).self) { try familyStore.recordConsent(version: "1") }
        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Family>()).first)
        #expect(saved.consentVersion == "0")
        #expect(familyStore.needsConsent)
    }

    @Test func theDemoFamilyIsCurrent() throws {
        // The demo Family is created with version "1", so the gate never shows the cards in demo mode.
        let (familyStore, _, _, _) = make()
        try familyStore.createFamily(displayName: "Demo caregiver", consentVersion: "1")
        #expect(!familyStore.needsConsent)
    }
}
