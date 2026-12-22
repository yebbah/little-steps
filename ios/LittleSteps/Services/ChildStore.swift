import Foundation
import Observation
import SwiftData

/// A sensitivity in a draft. `id` is nil for a new one.
struct SensitivityDraft: Codable, Equatable {
    var id: UUID?
    var text: String
    var avoid: Bool

    init(id: UUID? = nil, text: String, avoid: Bool) {
        self.id = id
        self.text = text
        self.avoid = avoid
    }
}

/// The editable fields of the Child Profile. Also the revision snapshot, with every sensitivity ID filled in.
struct ChildProfileDraft: Codable, Equatable {
    var nickname: String = ""
    var ageBand: String = ""
    var interests: [String] = []
    var materials: [String] = []
    var engagementNotes: String = ""
    var sensitivities: [SensitivityDraft] = []
}

/// The Store for the Child Profile and its sensitivities (spine AD-4, AD-5, AD-10).
@MainActor
@Observable
final class ChildStore {
    @ObservationIgnored let store: StoreContext

    init(_ store: StoreContext) { self.store = store }

    /// The one Child Profile, if saved.
    var profile: ChildProfile? { try? store.context.fetch(FetchDescriptor<ChildProfile>()).first }

    /// Creates the profile, or edits the existing one. Changing the sensitivities (set, text or "avoid")
    /// increments `Family.restrictionSetVersion` by 1 in the same save.
    @discardableResult
    func saveChildProfile(_ draft: ChildProfileDraft) throws -> ChildProfile {
        let clean = Self.cleaned(draft)
        guard !clean.nickname.isEmpty else { throw StoreError.invalid("nickname") }
        let ids = clean.sensitivities.compactMap(\.id)
        guard Set(ids).count == ids.count else { throw StoreError.invalid("sensitivity") }
        guard let family = try store.context.fetch(FetchDescriptor<Family>()).first else { throw StoreError.noFamily }
        return try store.perform { attribution in
            let existing = try store.context.fetch(FetchDescriptor<ChildProfile>()).first
            let profile: ChildProfile
            let before: [SensitivityKey]
            if let existing {
                profile = existing
                before = Self.keys(existing.sensitivities.map { SensitivityDraft(id: $0.id, text: $0.text, avoid: $0.avoid) })
            } else {
                profile = ChildProfile(familyID: family.id, nickname: clean.nickname, createdAt: attribution.recordedAt)
                store.context.insert(profile)
                profile.family = family
                before = []
            }
            profile.nickname = clean.nickname
            profile.ageBand = clean.ageBand
            profile.interests = clean.interests
            profile.materials = clean.materials
            profile.engagementNotes = clean.engagementNotes
            try reconcile(profile, draft: clean, family: family)
            let snapshot = Self.snapshot(of: profile)
            let revision = try RevisionLog.append(ChildProfileRevision.self, to: profile,
                                                  kind: existing == nil ? .created : .edited, snapshot: snapshot,
                                                  attribution: attribution, in: store)
            revision.familyID = family.id
            revision.family = family
            if Self.keys(snapshot.sensitivities) != before { family.restrictionSetVersion += 1 }
            store.audit(.childProfileSaved, subjectID: profile.id, family: family, attribution: attribution)
            return profile
        }
    }

    /// The snapshot equal to the profile's current fields.
    static func snapshot(of profile: ChildProfile) -> ChildProfileDraft {
        ChildProfileDraft(nickname: profile.nickname, ageBand: profile.ageBand, interests: profile.interests,
                          materials: profile.materials, engagementNotes: profile.engagementNotes,
                          sensitivities: profile.sensitivities.sorted { ($0.ordinal, $0.id.uuidString) < ($1.ordinal, $1.id.uuidString) }
                              .map { SensitivityDraft(id: $0.id, text: $0.text, avoid: $0.avoid) })
    }

    private func reconcile(_ profile: ChildProfile, draft: ChildProfileDraft, family: Family) throws {
        let kept = Set(draft.sensitivities.compactMap(\.id))
        for old in profile.sensitivities where !kept.contains(old.id) {
            profile.sensitivities.removeAll { $0.id == old.id }
            store.context.delete(old)
        }
        for (index, item) in draft.sensitivities.enumerated() {
            if let id = item.id, let match = profile.sensitivities.first(where: { $0.id == id }) {
                match.text = item.text
                match.avoid = item.avoid
                match.ordinal = index
            } else if item.id != nil {
                throw StoreError.invalid("sensitivity")
            } else {
                let new = Sensitivity(familyID: family.id, childProfileID: profile.id, text: item.text, avoid: item.avoid)
                new.ordinal = index
                store.context.insert(new)
                new.profile = profile
            }
        }
    }

    private struct SensitivityKey: Comparable, Equatable {
        let id: String, text: String, avoid: Bool
        static func < (a: Self, b: Self) -> Bool { (a.id, a.text, a.avoid ? 1 : 0) < (b.id, b.text, b.avoid ? 1 : 0) }
    }

    private static func keys(_ items: [SensitivityDraft]) -> [SensitivityKey] {
        items.map { SensitivityKey(id: $0.id?.uuidString ?? "", text: $0.text, avoid: $0.avoid) }.sorted()
    }

    private static func cleaned(_ draft: ChildProfileDraft) -> ChildProfileDraft {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        func list(_ l: [String]) -> [String] { l.map(trim).filter { !$0.isEmpty } }
        return ChildProfileDraft(
            nickname: trim(draft.nickname), ageBand: trim(draft.ageBand), interests: list(draft.interests),
            materials: list(draft.materials), engagementNotes: trim(draft.engagementNotes),
            sensitivities: draft.sensitivities.compactMap {
                let text = trim($0.text)
                return text.isEmpty ? nil : SensitivityDraft(id: $0.id, text: text, avoid: $0.avoid)
            })
    }
}
