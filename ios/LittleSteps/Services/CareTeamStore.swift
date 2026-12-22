import Foundation
import Observation
import SwiftData

/// The editable fields of a Care Team Member. Also the revision snapshot.
struct CareTeamMemberDraft: Codable, Equatable {
    var role: CareRole = .other
    var customRole: String = ""
    var discipline: String = ""
    var careSetting: CareSetting = .clinic
    var displayLabel: String = ""
}

/// The Store for the Care Team: members, the Family's Prompt Levels, per-member mappings and Status Vocabulary
/// terms (spine AD-4, AD-5). Levels and terms are retire-only.
@MainActor
@Observable
final class CareTeamStore {
    @ObservationIgnored let store: StoreContext

    init(_ store: StoreContext) { self.store = store }

    // MARK: Reads

    var members: [CareTeamMember] {
        ((try? store.context.fetch(FetchDescriptor<CareTeamMember>())) ?? []).sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }

    func promptLevels(includeRetired: Bool) -> [PromptLevel] { (try? fetchLevels(includeRetired: includeRetired)) ?? [] }

    private func fetchLevels(includeRetired: Bool) throws -> [PromptLevel] {
        try store.context.fetch(FetchDescriptor<PromptLevel>())
            .filter { includeRetired || $0.retiredAt == nil }.sorted { $0.ordinal < $1.ordinal }
    }

    /// The levels a new record may choose: active ones only.
    func promptLevelChoices() -> [PromptLevel] { promptLevels(includeRetired: false) }

    /// A level by ID, retired or not.
    func promptLevel(id: UUID) -> PromptLevel? { promptLevels(includeRetired: true).first { $0.id == id } }

    func defaultTerms(includeRetired: Bool) -> [StatusVocabularyTerm] { terms(memberID: nil, includeRetired: includeRetired) }

    func terms(for member: CareTeamMember, includeRetired: Bool) -> [StatusVocabularyTerm] {
        terms(memberID: member.id, includeRetired: includeRetired)
    }

    /// The member's own wording for a level, or the level's label when the mapping is blank or missing.
    func label(of level: PromptLevel, for member: CareTeamMember) -> String {
        let mapped = ((try? store.context.fetch(FetchDescriptor<PromptLevelMapping>())) ?? [])
            .first { $0.memberID == member.id && $0.levelID == level.id }?.label ?? ""
        return mapped.isEmpty ? level.label : mapped
    }

    private func terms(memberID: UUID?, includeRetired: Bool) -> [StatusVocabularyTerm] {
        (try? fetchTerms(memberID: memberID, includeRetired: includeRetired)) ?? []
    }

    private func fetchTerms(memberID: UUID?, includeRetired: Bool) throws -> [StatusVocabularyTerm] {
        try store.context.fetch(FetchDescriptor<StatusVocabularyTerm>())
            .filter { $0.memberID == memberID && (includeRetired || $0.retiredAt == nil) }
            .sorted { $0.ordinal < $1.ordinal }
    }

    // MARK: Seeding

    /// Inserts the default levels and terms. Called only nested, from `FamilyStore.createFamily`.
    func seedFamilyDefaults(for family: Family, attribution: Attribution) throws {
        guard store.isPerforming else { throw StoreError.invalid("seed outside perform") }
        for (i, label) in DefaultCareTerms.promptLevels.enumerated() {
            let level = PromptLevel(familyID: family.id, label: label, ordinal: i)
            store.context.insert(level)
            level.family = family
        }
        for (i, label) in DefaultCareTerms.statusTerms.enumerated() {
            let term = StatusVocabularyTerm(familyID: family.id, memberID: nil, label: label, ordinal: i)
            store.context.insert(term)
            term.family = family
        }
    }

    // MARK: Members

    /// Adds a member with copies of the active Family-default terms and one blank mapping per active level.
    @discardableResult
    func addMember(_ draft: CareTeamMemberDraft) throws -> CareTeamMember {
        let clean = try Self.validated(draft)
        let family = try requireFamily()
        return try store.perform { attribution in
            let member = CareTeamMember(familyID: family.id, createdAt: attribution.recordedAt)
            store.context.insert(member)
            member.family = family
            apply(clean, to: member)
            for term in try fetchTerms(memberID: nil, includeRetired: false) {
                let copy = StatusVocabularyTerm(familyID: family.id, memberID: member.id, label: term.label, ordinal: term.ordinal)
                store.context.insert(copy)
                copy.family = family
            }
            for level in try fetchLevels(includeRetired: false) {
                let mapping = PromptLevelMapping(familyID: family.id, memberID: member.id, levelID: level.id)
                store.context.insert(mapping)
                mapping.family = family
            }
            try appendRevision(member, kind: .created, draft: clean, family: family, attribution: attribution)
            store.audit(.careTeamMemberAdded, subjectID: member.id, family: family, attribution: attribution)
            return member
        }
    }

    func editMember(_ member: CareTeamMember, _ draft: CareTeamMemberDraft) throws {
        let clean = try Self.validated(draft)
        let family = try requireFamily()
        try store.perform { attribution in
            apply(clean, to: member)
            try appendRevision(member, kind: .edited, draft: clean, family: family, attribution: attribution)
            store.audit(.careTeamMemberEdited, subjectID: member.id, family: family, attribution: attribution)
        }
    }

    static func snapshot(of member: CareTeamMember) -> CareTeamMemberDraft {
        CareTeamMemberDraft(role: member.role ?? .other, customRole: member.customRole, discipline: member.discipline,
                            careSetting: member.careSetting ?? .clinic, displayLabel: member.displayLabel)
    }

    // MARK: Prompt Levels

    @discardableResult
    func addPromptLevel(label: String) throws -> PromptLevel {
        let text = try Self.label(label)
        let family = try requireFamily()
        return try store.perform { attribution in
            let next = (try fetchLevels(includeRetired: true).map(\.ordinal).max() ?? -1) + 1
            let level = PromptLevel(familyID: family.id, label: text, ordinal: next)
            store.context.insert(level)
            level.family = family
            store.audit(.promptLevelChanged, subjectID: level.id, family: family, attribution: attribution)
            return level
        }
    }

    func renamePromptLevel(_ level: PromptLevel, label: String) throws {
        let text = try Self.label(label)
        let family = try requireFamily()
        try store.perform { attribution in
            level.label = text
            store.audit(.promptLevelChanged, subjectID: level.id, family: family, attribution: attribution)
        }
    }

    func retirePromptLevel(_ level: PromptLevel) throws {
        let family = try requireFamily()
        try store.perform { attribution in
            guard level.retiredAt == nil else { throw StoreError.invalid("already retired") }
            level.retiredAt = attribution.recordedAt
            store.audit(.promptLevelChanged, subjectID: level.id, family: family, attribution: attribution)
        }
    }

    /// Sets a member's wording for a level; blank = the level's label.
    func setMapping(member: CareTeamMember, level: PromptLevel, label: String) throws {
        let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let family = try requireFamily()
        try store.perform { attribution in
            let all = try store.context.fetch(FetchDescriptor<PromptLevelMapping>())
            if let mapping = all.first(where: { $0.memberID == member.id && $0.levelID == level.id }) {
                mapping.label = text
            } else {
                let mapping = PromptLevelMapping(familyID: family.id, memberID: member.id, levelID: level.id, label: text)
                store.context.insert(mapping)
                mapping.family = family
            }
            store.audit(.promptLevelChanged, subjectID: level.id, family: family, attribution: attribution)
        }
    }

    // MARK: Status Vocabulary

    /// Adds a term to a member's list, or to the Family defaults when `member` is nil.
    @discardableResult
    func addTerm(label: String, member: CareTeamMember? = nil) throws -> StatusVocabularyTerm {
        let text = try Self.label(label)
        let family = try requireFamily()
        return try store.perform { attribution in
            let all = try store.context.fetch(FetchDescriptor<StatusVocabularyTerm>()).filter { $0.memberID == member?.id }
            let term = StatusVocabularyTerm(familyID: family.id, memberID: member?.id, label: text,
                                            ordinal: (all.map(\.ordinal).max() ?? -1) + 1)
            store.context.insert(term)
            term.family = family
            store.audit(.statusTermChanged, subjectID: term.id, family: family, attribution: attribution)
            return term
        }
    }

    func renameTerm(_ term: StatusVocabularyTerm, label: String) throws {
        let text = try Self.label(label)
        let family = try requireFamily()
        try store.perform { attribution in
            term.label = text
            store.audit(.statusTermChanged, subjectID: term.id, family: family, attribution: attribution)
        }
    }

    func retireTerm(_ term: StatusVocabularyTerm) throws {
        let family = try requireFamily()
        try store.perform { attribution in
            guard term.retiredAt == nil else { throw StoreError.invalid("already retired") }
            term.retiredAt = attribution.recordedAt
            store.audit(.statusTermChanged, subjectID: term.id, family: family, attribution: attribution)
        }
    }

    // MARK: Helpers

    private func requireFamily() throws -> Family {
        guard let family = try store.context.fetch(FetchDescriptor<Family>()).first else { throw StoreError.noFamily }
        return family
    }

    private func apply(_ draft: CareTeamMemberDraft, to member: CareTeamMember) {
        member.role = draft.role
        member.customRole = draft.customRole
        member.discipline = draft.discipline
        member.careSetting = draft.careSetting
        member.displayLabel = draft.displayLabel
    }

    private func appendRevision(_ member: CareTeamMember, kind: RevisionKind, draft: CareTeamMemberDraft,
                                family: Family, attribution: Attribution) throws {
        let revision = try RevisionLog.append(CareTeamMemberRevision.self, to: member, kind: kind, snapshot: draft,
                                              attribution: attribution, in: store)
        revision.familyID = family.id
        revision.family = family
    }

    private static func label(_ raw: String) throws -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw StoreError.invalid("label") }
        return text
    }

    private static func validated(_ draft: CareTeamMemberDraft) throws -> CareTeamMemberDraft {
        func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        var clean = CareTeamMemberDraft(role: draft.role, customRole: trim(draft.customRole), discipline: trim(draft.discipline),
                                        careSetting: draft.careSetting, displayLabel: trim(draft.displayLabel))
        if clean.role == .other { guard !clean.customRole.isEmpty else { throw StoreError.invalid("customRole") } }
        else { clean.customRole = "" }
        return clean
    }
}
