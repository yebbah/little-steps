import CryptoKit
import Foundation
import Observation

/// UUIDv5 (RFC 9562): the stable ID of a curated item from its slug (spine AD-3).
enum UUIDv5 {
    static func make(namespace: UUID, name: String) -> UUID {
        var input = withUnsafeBytes(of: namespace.uuid) { Array($0) }
        input += Array(name.utf8)
        var bytes = Array(Insecure.SHA1.hash(data: input).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    static func curated(_ slug: String) -> UUID { make(namespace: ContentNamespace.uuid, name: slug) }
}

extension CuratedActivity { var id: UUID { UUIDv5.curated(slug) } }
extension CuratedCue { var id: UUID { UUIDv5.curated(slug) } }
extension CoachTip { var id: UUID { UUIDv5.curated(slug) } }

/// The curated Activities, Cues and Coach Tips in the app bundle (spine AD-3, AD-10, AD-15). It reads the JSON
/// once, keeps it in memory and is read-only: curated content is never written to SwiftData. Every read passes
/// `Guardrail.check` against the live Restriction set, so only items that pass are returned. If the set cannot
/// be read, no item is returned.
@MainActor
@Observable
final class ContentLibrary {
    @ObservationIgnored private let loader: () throws -> ContentBundle
    @ObservationIgnored private let restrictions: () throws -> RestrictionSet
    @ObservationIgnored private var cached: ContentBundle?
    /// How many times the files were parsed (tests check it stays 1).
    @ObservationIgnored private(set) var loadCount = 0
    /// True after the files could not be read, so an empty library is not mistaken for "everything restricted".
    @ObservationIgnored private(set) var loadFailed = false

    /// `restrictions` is called on every read, for example `{ try goalStore.restrictionSet() }`.
    init(bundle: Bundle = .main, restrictions: @escaping () throws -> RestrictionSet) {
        self.loader = { try ContentLibrary.load(from: bundle) }
        self.restrictions = restrictions
    }

    /// For tests: a custom loader in place of the bundle.
    init(loader: @escaping () throws -> ContentBundle, restrictions: @escaping () throws -> RestrictionSet) {
        self.loader = loader
        self.restrictions = restrictions
    }

    struct LoadError: Error, CustomStringConvertible {
        var file: String
        var underlying: String
        var description: String { "\(file): \(underlying)" }
    }

    private nonisolated struct ActivityFile: Decodable { var activities: [CuratedActivity] }
    private nonisolated struct TipFile: Decodable { var coachTips: [CoachTip] }

    /// Reads and decodes both files. A failure names the file.
    nonisolated static func load(from bundle: Bundle) throws -> ContentBundle {
        func read<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
            guard let url = bundle.url(forResource: name, withExtension: "json") else {
                throw LoadError(file: "\(name).json", underlying: "not in the bundle")
            }
            do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: url)) }
            catch { throw LoadError(file: "\(name).json", underlying: String(describing: error)) }
        }
        return ContentBundle(activities: try read("activities", as: ActivityFile.self).activities,
                             coachTips: try read("coach-tips", as: TipFile.self).coachTips)
    }

    /// The whole library, before the Guardrail. Empty when the files cannot be read.
    private var content: ContentBundle {
        if let cached { return cached }
        loadCount += 1
        let loaded: ContentBundle
        do { loaded = try loader() }
        catch {
            Log.data.fault("Curated content could not be read: \(String(describing: error), privacy: .public)")
            loadFailed = true
            loaded = ContentBundle(activities: [], coachTips: [])
        }
        cached = loaded
        return loaded
    }

    /// Every curated item in the bundle, unchecked. For validation tests only; screens use the checked reads.
    var unfilteredContent: ContentBundle { content }

    // MARK: Reads

    func activities(scope: GuardrailScope) -> [CuratedActivity] {
        let all = content.activities
        let kept = keptIDs(all.map { GuardrailItem(id: $0.id, kind: .activity, origin: .curated, text: $0.guardrailText) }, scope: scope)
        return all.filter { kept.contains($0.id) }
    }

    /// Activities that serve a Goal Domain (compared by name, ignoring case), or whose own Domain is that name.
    func activities(forGoalDomain domain: String, scope: GuardrailScope) -> [CuratedActivity] {
        activities(scope: scope).filter { Self.matches(domain, in: $0.goalDomains + [$0.domain]) }
    }

    /// Coach Tips for any of the Goal Domains, optionally only those meant for `when`.
    func coachTips(forGoalDomains domains: [String], when: CoachTipWhen? = nil, scope: GuardrailScope) -> [CoachTip] {
        checked(content.coachTips.filter { tip in
            (when.map { tip.when.contains($0) } ?? true) && domains.contains { Self.matches($0, in: tip.goalDomains) }
        }, scope: scope)
    }

    /// The Coach Tips with these slugs, in the order given. Unknown and dropped slugs are left out.
    func coachTips(forSlugs slugs: [String], scope: GuardrailScope) -> [CoachTip] {
        let bySlug = Dictionary(content.coachTips.map { ($0.slug, $0) }, uniquingKeysWith: { first, _ in first })
        return checked(slugs.compactMap { bySlug[$0] }, scope: scope)
    }

    /// One Activity by ID, or nil when it does not exist or the Guardrail drops it.
    func activity(id: UUID, scope: GuardrailScope) -> CuratedActivity? {
        guard let found = content.activities.first(where: { $0.id == id }) else { return nil }
        let item = GuardrailItem(id: found.id, kind: .activity, origin: .curated, text: found.guardrailText)
        return keptIDs([item], scope: scope).contains(found.id) ? found : nil
    }

    /// The Cues of an Activity, only when `activity(id:scope:)` returns it; otherwise empty.
    func cues(of activityID: UUID, scope: GuardrailScope) -> [CuratedCue] {
        activity(id: activityID, scope: scope)?.cues ?? []
    }

    private func checked(_ tips: [CoachTip], scope: GuardrailScope) -> [CoachTip] {
        let kept = keptIDs(tips.map { GuardrailItem(id: $0.id, kind: .coachTip, origin: .curated, text: $0.text) }, scope: scope)
        return tips.filter { kept.contains($0.id) }
    }

    // MARK: Guardrail

    /// The IDs the Guardrail keeps. If the live set cannot be read, nothing is kept.
    private func keptIDs(_ items: [GuardrailItem], scope: GuardrailScope) -> Set<UUID> {
        let set = try? restrictions()
        let decisions = Guardrail.check(items, restrictions: set, scope: scope)
        return Set(decisions.filter { $0.outcome == .keep }.map(\.itemID))
    }

    private static func matches(_ domain: String, in names: [String]) -> Bool {
        let wanted = domain.trimmingCharacters(in: .whitespaces).lowercased()
        return !wanted.isEmpty && names.contains { $0.lowercased() == wanted }
    }
}
