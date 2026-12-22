import Foundation
import SwiftData

enum RevisionKind: String, Codable, CaseIterable, Sendable {
    case created, edited, voided
}

/// A full-snapshot revision of an aggregate (spine AD-5). Each aggregate has its own `@Model` conforming to this.
protocol RevisionModel: PersistentModel {
    var id: UUID { get }
    var aggregateID: UUID { get }
    var caregiverID: UUID { get }
    var recordedAt: Date { get }
    var basedOnRevisionID: UUID? { get }
    var kindRaw: String { get }
    var snapshot: Data { get }

    init(aggregateID: UUID, caregiverID: UUID, recordedAt: Date, basedOnRevisionID: UUID?, kind: RevisionKind, snapshot: Data)
}

/// An aggregate that points at its latest revision.
protocol Revisioned: AnyObject {
    var id: UUID { get }
    var latestRevisionID: UUID? { get set }
}

/// Appends revisions. Every call must run inside `StoreContext.perform`; nothing here saves. Snapshots use one
/// date strategy (the `Codable` default) on both the encode and decode side. Like `perform`, these calls are
/// synchronous: never suspend between them, since the context and attribution are shared state.
enum RevisionLog {
    @discardableResult
    static func append<A: Revisioned, R: RevisionModel, S: Encodable>(
        _ type: R.Type, to aggregate: A, kind: RevisionKind, snapshot: S,
        attribution: Attribution, in store: StoreContext
    ) throws -> R {
        try append(type, to: aggregate, kind: kind, data: encode(snapshot), attribution: attribution, in: store)
    }

    /// Appends a `voided` revision that carries the last snapshot.
    @discardableResult
    static func void<A: Revisioned, R: RevisionModel>(
        _ type: R.Type, aggregate: A, attribution: Attribution, in store: StoreContext
    ) throws -> R {
        guard let latest = try latest(type, of: aggregate, in: store) else { throw StoreError.invalid("no revision to void") }
        guard latest.kindRaw != RevisionKind.voided.rawValue else { throw StoreError.invalid("already voided") }
        return try append(type, to: aggregate, kind: .voided, data: latest.snapshot, attribution: attribution, in: store)
    }

    /// The latest revision of `aggregate`, or `nil` if it has none.
    static func latest<A: Revisioned, R: RevisionModel>(_ type: R.Type, of aggregate: A, in store: StoreContext) throws -> R? {
        guard let id = aggregate.latestRevisionID else { return nil }
        // Filtered in memory: a predicate over a protocol-typed property does not compile for a generic model.
        return try store.context.fetch(FetchDescriptor<R>()).first { $0.id == id }
    }

    static func latestSnapshot<A: Revisioned, R: RevisionModel, S: Decodable>(
        _ type: R.Type, of aggregate: A, as snapshotType: S.Type, in store: StoreContext
    ) throws -> S? {
        guard let revision = try latest(type, of: aggregate, in: store) else { return nil }
        return try JSONDecoder().decode(S.self, from: revision.snapshot)
    }

    private static func append<A: Revisioned, R: RevisionModel>(
        _ type: R.Type, to aggregate: A, kind: RevisionKind, data: Data,
        attribution: Attribution, in store: StoreContext
    ) throws -> R {
        guard store.isPerforming else { throw StoreError.invalid("revision written outside perform") }
        let revision = R(aggregateID: aggregate.id, caregiverID: attribution.caregiverID, recordedAt: attribution.recordedAt,
                         basedOnRevisionID: aggregate.latestRevisionID, kind: kind, snapshot: data)
        store.context.insert(revision)
        aggregate.latestRevisionID = revision.id
        return revision
    }

    private static func encode<S: Encodable>(_ snapshot: S) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(snapshot)
    }
}
