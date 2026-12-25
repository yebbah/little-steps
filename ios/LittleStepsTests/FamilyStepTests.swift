import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct FamilyStepTests {
    private static let agreed = Date(timeIntervalSince1970: 1_799_000_000)
    private static let held = HeldConsent(version: "1", agreedAt: agreed)

    private final class Box { var context: ModelContext? }

    private func make(failing: (() -> Bool)? = nil) -> (FamilyStore, StoreContext, ModelContainer) {
        let box = Box()
        let (store, container, _) = StoreContextTests.makeStore(now: { Self.agreed }, saveAction: {
            if failing?() == true { throw StoreError.invalid("save") }
            try box.context?.save()
        })
        box.context = store.context
        return (FamilyStore(store), store, container)
    }

    private func counts(_ container: ModelContainer) throws -> (Int, Int, Int) {
        let c = ModelContext(container)
        return (try c.fetch(FetchDescriptor<Family>()).count, try c.fetch(FetchDescriptor<Caregiver>()).count,
                try c.fetch(FetchDescriptor<AuditEvent>()).count)
    }

    @Test func continueCreatesTheFamilyAndRoutesToTheTabs() throws {
        let (familyStore, store, container) = make()
        var created = 0
        let model = FamilyStepModel(familyStore: familyStore, held: Self.held, onCreated: { created += 1 })
        model.name = "  Sam  "
        model.submit()
        #expect(created == 1 && model.isCreated && model.errorKey == nil && model.failureCount == 0)
        let fresh = ModelContext(container)
        let family = try #require(try fresh.fetch(FetchDescriptor<Family>()).first)
        #expect(family.weekStart == .monday && family.consentVersion == "1" && family.consentedAt == Self.agreed)
        let caregivers = try fresh.fetch(FetchDescriptor<Caregiver>())
        #expect(caregivers.map(\.displayName) == ["Sam"] && store.localCaregiverID == caregivers.first?.id)
        let kinds = Set(try fresh.fetch(FetchDescriptor<AuditEvent>()).compactMap { $0.kind?.rawValue })
        #expect(kinds.isSuperset(of: ["consentGiven", "familyCreated"]))
        #expect(familyStore.consentGate(held: Self.held) == .tabs)
        model.submit()
        #expect(created == 1, "a second tap does nothing")
    }

    @Test func anEmptyNameShowsItsErrorAndSavesNothing() throws {
        let (familyStore, _, container) = make()
        var created = 0
        let model = FamilyStepModel(familyStore: familyStore, held: Self.held, onCreated: { created += 1 })
        model.name = "   "
        model.submit()
        #expect(model.errorKey == "name.error.empty" && created == 0)
        #expect(Copy.string(try #require(model.errorKey)) == "Add a name to continue.")
        let c = try counts(container)
        #expect(c.0 == 0 && c.1 == 0 && c.2 == 0)
    }

    @Test func aLongNameShowsItsErrorAndSavesNothing() throws {
        let (familyStore, _, container) = make()
        let model = FamilyStepModel(familyStore: familyStore, held: Self.held, onCreated: {})
        model.name = String(repeating: "a", count: 41)
        model.submit()
        #expect(model.errorKey == "name.error.tooLong")
        let c = try counts(container)
        #expect(c.0 == 0 && c.1 == 0 && c.2 == 0)
        model.name = "Sam"
        model.submit()
        #expect(model.errorKey == nil && model.isCreated, "the error clears once the name is fine")
    }

    @Test func aFailedCreateKeepsTheStepAndLeavesTheStoreEmpty() throws {
        var failing = true
        let (familyStore, store, container) = make(failing: { failing })
        var created = 0
        let model = FamilyStepModel(familyStore: familyStore, held: Self.held, onCreated: { created += 1 })
        model.name = "Sam"
        model.submit()
        #expect(model.failureCount == 1 && !model.isCreated && created == 0)
        let c = try counts(container)
        #expect(c.0 == 0 && c.1 == 0 && c.2 == 0 && store.localCaregiverID == nil)
        #expect(Copy.string("familyStep.createFailed") == "Couldn't create your family just now. Nothing was kept. Try again.")
        failing = false
        model.submit()
        #expect(model.isCreated && created == 1)
    }

    @Test func killedAfterAgreeStartsAtTheCardsAgain() {
        let (familyStore, store, _) = make()
        let first = ConsentFlowModel(familyStore: familyStore, onHeld: { _ in }, onRecorded: {})
        first.start()
        first.next(); first.next(); first.agree() // the flag is cleared on agree; then the app is killed
        #expect(!store.consentCardsShown)
        #expect(familyStore.consentGate(held: nil) == .consent)
        let relaunched = ConsentFlowModel(familyStore: familyStore, onHeld: { _ in }, onRecorded: {})
        relaunched.start()
        #expect(relaunched.step == .card(1))
    }

    @Test func editingTheNameClearsTheError() {
        let (familyStore, _, _) = make()
        let model = FamilyStepModel(familyStore: familyStore, held: Self.held, onCreated: {})
        model.submit()
        #expect(model.errorKey == "name.error.empty")
        model.name = "S"
        #expect(model.errorKey == nil)
    }

    @Test func familyExistsDecidesTheRouteAgain() throws {
        let (familyStore, _, _) = make()
        try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        var routed = 0
        let model = FamilyStepModel(familyStore: familyStore, held: Self.held, onCreated: { routed += 1 })
        model.name = "Alex"
        model.submit()
        #expect(routed == 1 && model.failureCount == 0)
    }

    @Test func todayShowsTheFirstRunLineUntilThereAreGoals() throws {
        #expect(TodayContent.introKey(goalCount: 0) == "empty.firstGoal")
        #expect(TodayContent.introKey(goalCount: 2) == "screen.today.intro")
        #expect(Copy.string("empty.firstGoal") == "Let's add your first goal.")
        let (_, store, _) = make()
        #expect(GoalStore(store).goalCount == 0)
        let container = LittleStepsApp.makeContainer(inMemory: true)
        StoreContextTests.keptContainers.append(container)
        let demoStore = StoreContext(container.mainContext, defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        try DemoData.load(family: FamilyStore(demoStore), child: ChildStore(demoStore),
                          careTeam: CareTeamStore(demoStore), goals: GoalStore(demoStore))
        #expect(GoalStore(demoStore).goalCount > 0)
    }

    @Test func theDemoCaregiverIsNamed() throws {
        let container = LittleStepsApp.makeContainer(inMemory: true)
        StoreContextTests.keptContainers.append(container)
        let demoStore = StoreContext(container.mainContext, defaults: UserDefaults(suiteName: "test-\(UUID().uuidString)")!)
        let family = FamilyStore(demoStore)
        try DemoData.load(family: family, child: ChildStore(demoStore), careTeam: CareTeamStore(demoStore), goals: GoalStore(demoStore))
        #expect(family.currentCaregiver?.displayName == "Demo caregiver")
        #expect(family.consentGate() == .tabs)
    }
}
