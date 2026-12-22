import Foundation
import SwiftData
import Testing
@testable import LittleSteps

/// A test-only aggregate and its revision model (spine AD-5), declared in the test target.
@Model
final class TestAggregate {
    var id: UUID = UUID()
    var latestRevisionID: UUID?
    init() {}
}

@Model
final class TestAggregateRevision {
    var id: UUID = UUID()
    var aggregateID: UUID = UUID()
    var caregiverID: UUID = UUID()
    var recordedAt: Date = Date(timeIntervalSince1970: 0)
    var basedOnRevisionID: UUID?
    var kindRaw: String = RevisionKind.created.rawValue
    var snapshot: Data = Data()

    init(aggregateID: UUID, caregiverID: UUID, recordedAt: Date, basedOnRevisionID: UUID?, kind: RevisionKind, snapshot: Data) {
        self.aggregateID = aggregateID
        self.caregiverID = caregiverID
        self.recordedAt = recordedAt
        self.basedOnRevisionID = basedOnRevisionID
        self.kindRaw = kind.rawValue
        self.snapshot = snapshot
    }
}

private struct Snap: Codable, Equatable { var title: String; var count: Int; var when: Date? = nil }

@MainActor
struct RevisionTests {
    private func make() throws -> (StoreContext, ModelContainer) {
        let schema = Schema(LittleStepsSchemaV1.models + [TestAggregate.self, TestAggregateRevision.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
        let suite = "test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        StoreContextTests.keptContainers.append(container)
        let store = StoreContext(container.mainContext, defaults: defaults)
        _ = try FamilyStore(store).createFamily(displayName: "Caregiver A", consentVersion: "1")
        return (store, container)
    }

    @Test func createEditVoidChainsRevisions() throws {
        let (store, container) = try make()
        let aggregate = TestAggregate()
        try store.perform { a in
            store.context.insert(aggregate)
            try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .created, snapshot: Snap(title: "one", count: 1), attribution: a, in: store)
        }
        try store.perform { a in
            try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .edited, snapshot: Snap(title: "two", count: 2), attribution: a, in: store)
        }
        try store.perform { a in
            try RevisionLog.void(TestAggregateRevision.self, aggregate: aggregate, attribution: a, in: store)
        }
        let revisions = try ModelContext(container).fetch(FetchDescriptor<TestAggregateRevision>())
        #expect(revisions.count == 3)
        let byID = Dictionary(uniqueKeysWithValues: revisions.map { ($0.id, $0) })
        let first = try #require(revisions.first { $0.basedOnRevisionID == nil })
        #expect(first.kindRaw == "created")
        let second = try #require(revisions.first { $0.basedOnRevisionID == first.id })
        let third = try #require(revisions.first { $0.basedOnRevisionID == second.id })
        #expect(third.kindRaw == "voided")
        #expect(aggregate.latestRevisionID == third.id)
        #expect(byID.count == 3)
        #expect(third.snapshot == second.snapshot)
        let latest = try RevisionLog.latestSnapshot(TestAggregateRevision.self, of: aggregate, as: Snap.self, in: store)
        #expect(latest == Snap(title: "two", count: 2))
    }

    @Test func aSnapshotWithAFractionalSecondDateRoundTrips() throws {
        let (store, _) = try make()
        let aggregate = TestAggregate()
        let when = Date(timeIntervalSinceReferenceDate: 800_000_000.123_456)
        try store.perform { a in
            store.context.insert(aggregate)
            try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .created, snapshot: Snap(title: "x", count: 1, when: when), attribution: a, in: store)
        }
        let back = try RevisionLog.latestSnapshot(TestAggregateRevision.self, of: aggregate, as: Snap.self, in: store)
        #expect(back?.when == when)
    }

    @Test func voidingTwiceThrows() throws {
        let (store, container) = try make()
        let aggregate = TestAggregate()
        try store.perform { a in
            store.context.insert(aggregate)
            try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .created, snapshot: Snap(title: "x", count: 1), attribution: a, in: store)
        }
        try store.perform { a in try RevisionLog.void(TestAggregateRevision.self, aggregate: aggregate, attribution: a, in: store) }
        #expect(throws: StoreError.invalid("already voided")) {
            try store.perform { a in try RevisionLog.void(TestAggregateRevision.self, aggregate: aggregate, attribution: a, in: store) }
        }
        #expect(try ModelContext(container).fetch(FetchDescriptor<TestAggregateRevision>()).count == 2)
    }

    @Test func snapshotsAreSortedKeyJSON() throws {
        let (store, _) = try make()
        let aggregate = TestAggregate()
        var revision: TestAggregateRevision?
        try store.perform { a in
            store.context.insert(aggregate)
            revision = try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .created, snapshot: Snap(title: "x", count: 1), attribution: a, in: store)
        }
        #expect(String(decoding: try #require(revision).snapshot, as: UTF8.self) == #"{"count":1,"title":"x"}"#)
    }

    @Test func appendingOutsidePerformThrowsAndNeverSaves() throws {
        let (store, container) = try make()
        let aggregate = TestAggregate()
        let attribution = Attribution(caregiverID: UUID(), recordedAt: Date())
        #expect(throws: StoreError.invalid("revision written outside perform")) {
            try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .created, snapshot: Snap(title: "x", count: 1), attribution: attribution, in: store)
        }
        #expect(try ModelContext(container).fetch(FetchDescriptor<TestAggregateRevision>()).isEmpty)
    }

    @Test func aFailureAfterAppendingSavesNoRevision() throws {
        let (store, container) = try make()
        let aggregate = TestAggregate()
        struct Boom: Error {}
        #expect(throws: Boom.self) {
            try store.perform { a in
                store.context.insert(aggregate)
                try RevisionLog.append(TestAggregateRevision.self, to: aggregate, kind: .created, snapshot: Snap(title: "x", count: 1), attribution: a, in: store)
                throw Boom()
            }
        }
        #expect(try ModelContext(container).fetch(FetchDescriptor<TestAggregateRevision>()).isEmpty)
    }
}

extension TestAggregate: Revisioned {}
extension TestAggregateRevision: RevisionModel {}
