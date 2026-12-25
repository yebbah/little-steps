import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct SettingsModelTests {
    private static let now = Date(timeIntervalSince1970: 1_799_236_800)

    private func make(create: Bool = true) throws -> (SettingsModel, FamilyStore, ModelContainer) {
        let (store, container, _) = StoreContextTests.makeStore(now: { Self.now })
        let familyStore = FamilyStore(store, timeZone: { TimeZone(identifier: "GMT")! })
        if create { try familyStore.createFamily(displayName: "Sam", consentVersion: "1") }
        let model = SettingsModel(familyStore: familyStore)
        model.load()
        return (model, familyStore, container)
    }

    @Test func prefillsTheNameAndOffersMondayAndSunday() throws {
        let (model, _, _) = try make()
        #expect(model.hasCaregiver && model.name == "Sam" && model.weekStart == .monday)
        #expect(model.weekStartDays == [.monday, .sunday])
    }

    @Test func renameSavesOnceAndAnUnchangedNameSavesNothing() throws {
        let (model, familyStore, container) = try make()
        model.name = "Alex"
        #expect(model.saveName() == .nameSaved)
        #expect(familyStore.currentCaregiver?.displayName == "Alex")
        let events = try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).filter { $0.kind == .displayNameChanged }
        #expect(events.count == 1)
        model.name = " Alex "
        #expect(model.saveName() == .nothing)
        #expect(try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).filter { $0.kind == .displayNameChanged }.count == 1)
    }

    @Test func badNamesShowTheFieldErrorAndSaveNothing() throws {
        let (model, familyStore, _) = try make()
        model.name = "  "
        #expect(model.saveName() == .nothing && model.nameErrorKey == "name.error.empty")
        model.name = String(repeating: "a", count: 41)
        #expect(model.nameErrorKey == nil, "editing clears the error")
        #expect(model.saveName() == .nothing && model.nameErrorKey == "name.error.tooLong")
        #expect(familyStore.currentCaregiver?.displayName == "Sam")
    }

    @Test func weekStartChoice() throws {
        let (model, familyStore, _) = try make()
        #expect(model.chooseWeekStart(.monday) == .nothing)
        #expect(model.chooseWeekStart(.sunday) == .weekStartChanged(.sunday))
        #expect(familyStore.family?.weekStart == .sunday && model.weekStart == .sunday)
        #expect(familyStore.family?.previousWeekStart == .monday, "pending from next week")
    }

    @Test func theStoredOtherDayStaysInTheChoices() throws {
        let (store, _, _) = StoreContextTests.makeStore(now: { Self.now })
        let familyStore = FamilyStore(store, timeZone: { TimeZone(identifier: "GMT")! })
        let family = try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        family.weekStart = .wednesday
        let model = SettingsModel(familyStore: familyStore)
        model.load()
        #expect(model.weekStartDays == [.monday, .sunday, .wednesday])
        #expect(model.chooseWeekStart(.monday) == .weekStartChanged(.monday))
        #expect(model.weekStartDays == [.monday, .sunday, .wednesday], "it does not disappear after a change")
    }

    @Test func anUnknownStoredWeekStartIsRepaired() throws {
        let (store, _, _) = StoreContextTests.makeStore(now: { Self.now })
        let familyStore = FamilyStore(store, timeZone: { TimeZone(identifier: "GMT")! })
        let family = try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        family.weekStartRaw = "someday"
        let model = SettingsModel(familyStore: familyStore)
        model.load()
        #expect(model.weekStart == nil)
        #expect(model.chooseWeekStart(.monday) == .weekStartChanged(.monday))
        #expect(family.weekStart == .monday)
    }

    @Test func noCaregiverHidesTheNameSection() throws {
        let (model, _, _) = try make(create: false)
        #expect(!model.hasCaregiver)
        #expect(model.chooseWeekStart(.sunday) == .failed, "no Family: nothing is saved")
    }

    @Test func aFailedSaveIsReported() throws {
        var failing = false
        final class Box { var context: ModelContext? }
        let box = Box()
        let (store, _, _) = StoreContextTests.makeStore(now: { Self.now }, saveAction: {
            if failing { throw StoreError.invalid("save") }
            try box.context?.save()
        })
        box.context = store.context
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Sam", consentVersion: "1")
        let model = SettingsModel(familyStore: familyStore)
        model.load()
        failing = true
        model.name = "Alex"
        #expect(model.saveName() == .failed)
        #expect(familyStore.currentCaregiver?.displayName == "Sam")
    }

    @Test func demoCaregiverIsPrefilled() throws {
        let (store, _, _) = StoreContextTests.makeStore(now: { Self.now })
        let familyStore = FamilyStore(store)
        try DemoData.load(family: familyStore, child: ChildStore(store), careTeam: CareTeamStore(store), goals: GoalStore(store))
        let model = SettingsModel(familyStore: familyStore)
        model.load()
        #expect(model.name == "Demo caregiver")
    }
}
