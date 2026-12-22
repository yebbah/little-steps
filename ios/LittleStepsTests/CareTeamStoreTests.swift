import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct CareTeamStoreTests {
    private func make(saveAction: (() throws -> Void)? = nil) throws -> (CareTeamStore, StoreContext, ModelContainer) {
        let (store, container, _) = StoreContextTests.makeStore(saveAction: saveAction)
        try FamilyStore(store).createFamily(displayName: "Caregiver A", consentVersion: "1")
        return (CareTeamStore(store), store, container)
    }

    private let slp = CareTeamMemberDraft(role: .slp, customRole: "", discipline: "", careSetting: .clinic, displayLabel: "")

    @Test func createFamilySeedsDefaultsInOneSave() throws {
        var saves = 0
        let (store, _, _) = StoreContextTests.makeStore(saveAction: { saves += 1 })
        try FamilyStore(store).createFamily(displayName: "Caregiver A", consentVersion: "1")
        #expect(saves == 1)
        let team = CareTeamStore(store)
        #expect(team.promptLevels(includeRetired: true).map(\.ordinal) == [0, 1, 2, 3, 4, 5])
        #expect(team.promptLevels(includeRetired: true).map(\.label) == DefaultCareTerms.promptLevels)
        #expect(team.defaultTerms(includeRetired: true).map(\.label) == DefaultCareTerms.statusTerms)
        #expect(team.defaultTerms(includeRetired: true).allSatisfy { $0.memberID == nil })
    }

    @Test func addMemberCopiesTermsAndMappings() throws {
        let (team, _, container) = try make()
        let member = try team.addMember(slp)
        let fresh = ModelContext(container)
        let terms = try fresh.fetch(FetchDescriptor<StatusVocabularyTerm>()).filter { $0.memberID == member.id }
        #expect(terms.count == 4)
        let defaultIDs = Set(team.defaultTerms(includeRetired: true).map(\.id))
        #expect(terms.allSatisfy { !defaultIDs.contains($0.id) })
        let maps = try fresh.fetch(FetchDescriptor<PromptLevelMapping>()).filter { $0.memberID == member.id }
        #expect(maps.count == 6 && maps.allSatisfy { $0.label.isEmpty })
        let revs = try fresh.fetch(FetchDescriptor<CareTeamMemberRevision>())
        #expect(revs.count == 1 && revs[0].kindRaw == "created")
        let kinds = try fresh.fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind)
        #expect(kinds.contains(.careTeamMemberAdded))
        #expect(member.role == .slp && member.careSetting == .clinic)
    }

    @Test func laterDefaultChangesAffectOnlyNewMembers() throws {
        let (team, _, _) = try make()
        let first = try team.addMember(slp)
        try team.retireTerm(team.defaultTerms(includeRetired: false)[0])
        try team.addTerm(label: "Emerging")
        let second = try team.addMember(slp)
        #expect(team.terms(for: first, includeRetired: false).count == 4)
        let labels = team.terms(for: second, includeRetired: false).map(\.label)
        #expect(labels.count == 4 && labels.contains("Emerging") && !labels.contains("Achieved"))
        #expect(team.defaultTerms(includeRetired: true).count == 5)
    }

    @Test func retiringAPromptLevel() throws {
        let (team, _, _) = try make()
        let level = team.promptLevelChoices()[2]
        try team.retirePromptLevel(level)
        #expect(level.retiredAt != nil)
        #expect(!team.promptLevelChoices().contains { $0.id == level.id })
        #expect(team.promptLevel(id: level.id)?.id == level.id)
        #expect(throws: StoreError.invalid("already retired")) { try team.retirePromptLevel(level) }
        let added = try team.addPromptLevel(label: "Hand over hand")
        #expect(added.ordinal == 6)
    }

    @Test func retiredTermsStayReadable() throws {
        let (team, _, _) = try make()
        let term = team.defaultTerms(includeRetired: false)[0]
        try team.retireTerm(term)
        #expect(throws: StoreError.invalid("already retired")) { try team.retireTerm(term) }
        #expect(team.defaultTerms(includeRetired: false).count == 3)
        #expect(team.defaultTerms(includeRetired: true).count == 4)
    }

    @Test func otherRoleNeedsText() throws {
        let (team, _, container) = try make()
        var d = slp
        d.role = .other
        d.customRole = "  "
        #expect(throws: StoreError.invalid("customRole")) { try team.addMember(d) }
        #expect(try ModelContext(container).fetch(FetchDescriptor<CareTeamMember>()).isEmpty)
        d.customRole = "Music therapist"
        #expect(try team.addMember(d).customRole == "Music therapist")
    }

    @Test func editChainsRevisionsAndSnapshotMatches() throws {
        let (team, store, container) = try make()
        let member = try team.addMember(slp)
        var d = CareTeamStore.snapshot(of: member)
        d.careSetting = .school
        d.displayLabel = "Therapist A"
        try team.editMember(member, d)
        let revs = try ModelContext(container).fetch(FetchDescriptor<CareTeamMemberRevision>()).sorted { $0.recordedAt < $1.recordedAt }
        #expect(revs.count == 2)
        let edited = try #require(revs.first { $0.kindRaw == "edited" })
        let created = try #require(revs.first { $0.kindRaw == "created" })
        #expect(edited.basedOnRevisionID == created.id && member.latestRevisionID == edited.id)
        let snap = try RevisionLog.latestSnapshot(CareTeamMemberRevision.self, of: member, as: CareTeamMemberDraft.self, in: store)
        #expect(snap == CareTeamStore.snapshot(of: member))
        #expect(member.careSetting == .school)
    }

    @Test func labelsMappingsAndBlankValidation() throws {
        let (team, _, _) = try make()
        let member = try team.addMember(slp)
        let level = team.promptLevelChoices()[1]
        #expect(team.label(of: level, for: member) == "Partial physical")
        try team.setMapping(member: member, level: level, label: " Hand-under-hand ")
        #expect(team.label(of: level, for: member) == "Hand-under-hand")
        try team.setMapping(member: member, level: level, label: "")
        #expect(team.label(of: level, for: member) == "Partial physical")
        let late = try team.addPromptLevel(label: "Extra")
        #expect(team.label(of: late, for: member) == "Extra")
        #expect(throws: StoreError.invalid("label")) { try team.addPromptLevel(label: " ") }
        #expect(throws: StoreError.invalid("label")) { try team.renameTerm(team.defaultTerms(includeRetired: false)[0], label: "") }
        try team.renamePromptLevel(level, label: "Light physical")
        #expect(team.promptLevel(id: level.id)?.label == "Light physical")
    }

    @Test func memberTermsCanBeAddedAndRetired() throws {
        let (team, _, _) = try make()
        let member = try team.addMember(slp)
        let term = try team.addTerm(label: "Mastered", member: member)
        #expect(term.memberID == member.id && term.ordinal == 4)
        try team.retireTerm(term)
        #expect(team.terms(for: member, includeRetired: false).count == 4)
        #expect(team.defaultTerms(includeRetired: true).count == 4)
    }

    @Test func deletingTheFamilyLeavesNothing() throws {
        let (team, store, container) = try make()
        _ = try team.addMember(slp)
        let family = try #require(try store.context.fetch(FetchDescriptor<Family>()).first)
        store.context.delete(family)
        try store.context.save()
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<CareTeamMember>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<CareTeamMemberRevision>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<PromptLevel>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<PromptLevelMapping>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<StatusVocabularyTerm>()).isEmpty)
    }

    private func audits(_ container: ModelContainer) throws -> [AuditEvent] {
        try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).sorted { $0.at < $1.at }
    }

    private func lastAudit(_ container: ModelContainer, _ kind: AuditKind) throws -> AuditEvent? {
        try ModelContext(container).fetch(FetchDescriptor<AuditEvent>()).last { $0.kind == kind }
    }

    @Test func writesAuditTheirKindAndSubject() throws {
        let (team, _, container) = try make()
        let member = try team.addMember(slp)
        #expect(try lastAudit(container, .careTeamMemberAdded)?.subjectID == member.id)
        try team.editMember(member, CareTeamMemberDraft(role: .ot, careSetting: .school))
        #expect(try lastAudit(container, .careTeamMemberEdited)?.subjectID == member.id)
        let level = try team.addPromptLevel(label: "Extra")
        #expect(try lastAudit(container, .promptLevelChanged)?.subjectID == level.id)
        let other = team.promptLevelChoices()[0]
        try team.renamePromptLevel(other, label: "Renamed")
        #expect(try lastAudit(container, .promptLevelChanged)?.subjectID == other.id)
        try team.retirePromptLevel(other)
        #expect(try lastAudit(container, .promptLevelChanged)?.subjectID == other.id)
        try team.setMapping(member: member, level: level, label: "x")
        #expect(try lastAudit(container, .promptLevelChanged)?.subjectID == level.id)
        let term = try team.addTerm(label: "New")
        #expect(try lastAudit(container, .statusTermChanged)?.subjectID == term.id)
        try team.renameTerm(term, label: "Newer")
        #expect(try lastAudit(container, .statusTermChanged)?.subjectID == term.id)
        try team.retireTerm(term)
        #expect(try lastAudit(container, .statusTermChanged)?.subjectID == term.id)
        let counts = Dictionary(grouping: try audits(container).compactMap(\.kind), by: { $0 }).mapValues(\.count)
        #expect(counts[.promptLevelChanged] == 4 && counts[.statusTermChanged] == 3)
    }

    @Test func aMemberAddedAfterRetiringALevelGetsFiveMappings() throws {
        let (team, _, container) = try make()
        let retired = team.promptLevelChoices()[0]
        try team.retirePromptLevel(retired)
        let member = try team.addMember(slp)
        let maps = try ModelContext(container).fetch(FetchDescriptor<PromptLevelMapping>()).filter { $0.memberID == member.id }
        #expect(maps.count == 5 && !maps.contains { $0.levelID == retired.id })
    }

    @Test func addMemberAndLevelWritesSaveOnce() throws {
        var saves = 0
        let (team, _, _) = try make(saveAction: { saves += 1 })
        saves = 0
        _ = try team.addMember(slp)
        #expect(saves == 1)
        saves = 0
        _ = try team.addPromptLevel(label: "Extra")
        #expect(saves == 1)
    }

    @Test func setMappingCreatesAMissingMapping() throws {
        let (team, store, _) = try make()
        let member = try team.addMember(slp)
        let late = try team.addPromptLevel(label: "Late")
        let before = try store.context.fetch(FetchDescriptor<PromptLevelMapping>()).count
        try team.setMapping(member: member, level: late, label: "Mine")
        #expect(try store.context.fetch(FetchDescriptor<PromptLevelMapping>()).count == before + 1)
        #expect(team.label(of: late, for: member) == "Mine")
    }

    @Test func editingFromOtherToSLPClearsCustomRole() throws {
        let (team, _, _) = try make()
        let member = try team.addMember(CareTeamMemberDraft(role: .other, customRole: "Music therapist"))
        try team.editMember(member, CareTeamMemberDraft(role: .slp, customRole: "Music therapist"))
        #expect(member.customRole.isEmpty && member.role == .slp)
    }
}
