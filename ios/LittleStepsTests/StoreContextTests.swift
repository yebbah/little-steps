import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct StoreContextTests {
    struct Failure: Error, Equatable { let tag: String }

    /// Containers made by the helpers live for the whole test run. A test that drops the container from the
    /// returned tuple (`let (store, _, _)`) would otherwise free it while its context is still in use, which
    /// traps inside SwiftData.
    nonisolated(unsafe) static var keptContainers: [ModelContainer] = []

    /// A store with a Family and Caregiver already saved, on its own in-memory container and defaults suite.
    static func makeStore(now: @escaping () -> Date = { Date(timeIntervalSince1970: 1_800_000_000) },
                          saveAction: (() throws -> Void)? = nil) -> (StoreContext, ModelContainer, UserDefaults) {
        let container = LittleStepsApp.makeContainer(inMemory: true)
        let suite = "test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        keptContainers.append(container)
        let store = StoreContext(container.mainContext, defaults: defaults, now: now, saveAction: saveAction)
        return (store, container, defaults)
    }

    static func seedCaregiver(_ store: StoreContext) throws {
        _ = try FamilyStore(store).createFamily(displayName: "Caregiver A", consentVersion: "1")
    }

    @Test func autosaveIsOff() {
        let (store, _, _) = Self.makeStore()
        #expect(store.context.autosaveEnabled == false)
    }

    @Test func noCaregiverMeansNothingRuns() {
        let (store, _, _) = Self.makeStore()
        var ran = false
        #expect(throws: StoreError.noCaregiver) { try store.perform { _ in ran = true } }
        #expect(!ran)
        store.localCaregiverID = UUID() // an ID with no record
        #expect(throws: StoreError.noCaregiver) { try store.perform { _ in ran = true } }
        #expect(!ran)
    }

    @Test func nestedCallsSaveOnceAtTheOutermost() throws {
        var saves = 0
        let (store, _, _) = Self.makeStore(saveAction: { saves += 1 })
        try Self.seedCaregiver(store)
        saves = 0
        try store.perform { _ in
            try store.perform { _ in
                try store.perform { _ in #expect(saves == 0) }
                #expect(saves == 0)
            }
            #expect(saves == 0)
        }
        #expect(saves == 1)
    }

    @Test func aNestedFailureSavesNothingEvenWhenCaught() throws {
        let (store, container, _) = Self.makeStore()
        try Self.seedCaregiver(store)
        let family = try #require(FamilyStore(store).family)
        let familyID = family.id
        #expect(throws: Failure(tag: "nested")) {
            try store.perform { attribution in
                store.audit(.weekStartChanged, subjectID: nil, family: family, attribution: attribution) // A
                do {
                    try store.perform { inner in
                        store.audit(.weekStartChanged, subjectID: nil, family: family, attribution: inner) // B
                        throw Failure(tag: "nested")
                    }
                } catch {}
            }
        }
        let fresh = ModelContext(container)
        let events = try fresh.fetch(FetchDescriptor<AuditEvent>())
        #expect(events.count == 2) // only the two from createFamily
        #expect(events.allSatisfy { $0.familyID == familyID && ($0.kind == .familyCreated || $0.kind == .consentGiven) })
    }

    @Test func aFirstErrorWinsAndNothingIsSavedAfterWards() throws {
        let (store, _, _) = Self.makeStore()
        try Self.seedCaregiver(store)
        #expect(throws: Failure(tag: "first")) {
            try store.perform { _ in
                do { try store.perform { _ in throw Failure(tag: "first") } } catch {}
                throw Failure(tag: "second")
            }
        }
        #expect(!store.isPerforming)
        // The store works again afterwards.
        try store.perform { _ in }
    }

    @Test func attributionIsFixedOncePerOutermostCall() throws {
        var tick = 0
        let (store, _, _) = Self.makeStore(now: { tick += 1; return Date(timeIntervalSince1970: Double(tick)) })
        try Self.seedCaregiver(store)
        var seen: [Attribution] = []
        try store.perform { outer in
            seen.append(outer)
            try store.perform { seen.append($0) }
            try store.perform { seen.append($0) }
        }
        #expect(Set(seen.map(\.recordedAt)).count == 1)
        #expect(Set(seen.map(\.caregiverID)).count == 1)
        var next: Attribution?
        try store.perform { next = $0 }
        #expect(next?.recordedAt != seen.first?.recordedAt)
    }

    @Test func aFailedSaveRollsBackAndRethrows() throws {
        let (store, container, _) = Self.makeStore(saveAction: { throw Failure(tag: "save") })
        #expect(throws: Failure(tag: "save")) {
            try store.performBootstrap { attribution in
                let family = Family(consentVersion: "1", consentedAt: attribution.recordedAt, createdAt: attribution.recordedAt)
                store.context.insert(family)
            }
        }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Family>()).isEmpty)
        #expect(try store.context.fetch(FetchDescriptor<Family>()).isEmpty)
    }
}
