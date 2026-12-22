import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct ChildStoreTests {
    private func make(saveAction: (() throws -> Void)? = nil) throws -> (ChildStore, FamilyStore, StoreContext, ModelContainer) {
        let (store, container, _) = StoreContextTests.makeStore(saveAction: saveAction)
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        return (ChildStore(store), familyStore, store, container)
    }

    private func draft(_ sensitivities: [SensitivityDraft] = []) -> ChildProfileDraft {
        ChildProfileDraft(nickname: "Nickname A", ageBand: "3-4", interests: ["trains"], materials: ["blocks"],
                          engagementNotes: "likes routine", sensitivities: sensitivities)
    }

    private func revisions(_ container: ModelContainer) throws -> [ChildProfileRevision] {
        try ModelContext(container).fetch(FetchDescriptor<ChildProfileRevision>()).sorted { $0.recordedAt < $1.recordedAt }
    }

    @Test func firstSaveCreatesProfileSensitivityRevisionAuditAndBumpsVersion() throws {
        let (child, familyStore, _, container) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "sticky textures", avoid: true)]))
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<ChildProfile>()).count == 1)
        let sens = try fresh.fetch(FetchDescriptor<Sensitivity>())
        #expect(sens.count == 1 && sens[0].avoid && sens[0].childProfileID == profile.id)
        let revs = try revisions(container)
        #expect(revs.count == 1 && revs[0].kindRaw == "created" && revs[0].basedOnRevisionID == nil)
        #expect(familyStore.family?.restrictionSetVersion == 1)
        let kinds = try fresh.fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind)
        #expect(kinds.contains(.childProfileSaved))
        let event = try #require(try fresh.fetch(FetchDescriptor<AuditEvent>()).first { $0.kind == .childProfileSaved })
        #expect(event.subjectID == profile.id)
    }

    @Test func aSecondSaveEditsTheSameProfile() throws {
        let (child, _, _, container) = try make()
        let first = try child.saveChildProfile(draft())
        var d = draft()
        d.interests = ["trains", "water play"]
        let second = try child.saveChildProfile(d)
        #expect(first.id == second.id)
        #expect(try ModelContext(container).fetch(FetchDescriptor<ChildProfile>()).count == 1)
        let revs = try revisions(container)
        #expect(revs.count == 2 && revs[1].kindRaw == "edited" && revs[1].basedOnRevisionID == revs[0].id)
        #expect(second.latestRevisionID == revs[1].id)
    }

    @Test func blankNicknameWritesNothing() throws {
        let (child, _, _, container) = try make()
        var d = draft()
        d.nickname = "  \n"
        #expect(throws: StoreError.invalid("nickname")) { try child.saveChildProfile(d) }
        #expect(try ModelContext(container).fetch(FetchDescriptor<ChildProfile>()).isEmpty)
        #expect(try revisions(container).isEmpty)
    }

    @Test func noFamilyThrowsBeforePerform() throws {
        let (store, _, _) = StoreContextTests.makeStore()
        #expect(throws: StoreError.noFamily) { try ChildStore(store).saveChildProfile(draft()) }
    }

    @Test func editWithoutSensitivityChangeKeepsTheVersion() throws {
        let (child, familyStore, _, _) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "loud noise", avoid: false)]))
        #expect(familyStore.family?.restrictionSetVersion == 1)
        var d = ChildStore.snapshot(of: profile)
        d.interests = ["music"]
        d.sensitivities[0].text = "  loud noise "
        try child.saveChildProfile(d)
        #expect(familyStore.family?.restrictionSetVersion == 1)
    }

    @Test func togglingAvoidBumpsTheVersionAndKeepsTheID() throws {
        let (child, familyStore, _, container) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "loud noise", avoid: true)]))
        var d = ChildStore.snapshot(of: profile)
        let id = try #require(d.sensitivities[0].id)
        d.sensitivities[0].avoid = false
        try child.saveChildProfile(d)
        #expect(familyStore.family?.restrictionSetVersion == 2)
        let sens = try ModelContext(container).fetch(FetchDescriptor<Sensitivity>())
        #expect(sens.map(\.id) == [id] && sens[0].avoid == false)
    }

    @Test func removingASensitivityDeletesItAndBumps() throws {
        let (child, familyStore, _, container) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "a", avoid: true), SensitivityDraft(text: "b", avoid: false)]))
        var d = ChildStore.snapshot(of: profile)
        d.sensitivities.removeAll { $0.text == "a" }
        try child.saveChildProfile(d)
        #expect(try ModelContext(container).fetch(FetchDescriptor<Sensitivity>()).map(\.text) == ["b"])
        #expect(familyStore.family?.restrictionSetVersion == 2)
    }

    @Test func blankEntriesAreDropped() throws {
        let (child, familyStore, _, container) = try make()
        var d = draft([SensitivityDraft(text: "  ", avoid: true)])
        d.interests = ["a", " ", ""]
        let profile = try child.saveChildProfile(d)
        #expect(profile.interests == ["a"])
        #expect(try ModelContext(container).fetch(FetchDescriptor<Sensitivity>()).isEmpty)
        #expect(familyStore.family?.restrictionSetVersion == 0)
    }

    @Test func latestSnapshotEqualsCurrentFieldsAndSavesOnce() throws {
        var saves = 0
        let (child, _, store, _) = try make(saveAction: { saves += 1 })
        saves = 0
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "x", avoid: true)]))
        #expect(saves == 1)
        var d = ChildStore.snapshot(of: profile)
        d.engagementNotes = "changed"
        try child.saveChildProfile(d)
        let snap = try RevisionLog.latestSnapshot(ChildProfileRevision.self, of: profile, as: ChildProfileDraft.self, in: store)
        #expect(snap == ChildStore.snapshot(of: profile))
        #expect(snap?.sensitivities.allSatisfy { $0.id != nil } == true)
    }

    @Test func deletingTheFamilyLeavesNothing() throws {
        let (child, _, store, container) = try make()
        try child.saveChildProfile(draft([SensitivityDraft(text: "x", avoid: true)]))
        let family = try #require(try store.context.fetch(FetchDescriptor<Family>()).first)
        store.context.delete(family)
        try store.context.save()
        let fresh = ModelContext(container)
        #expect(try fresh.fetch(FetchDescriptor<ChildProfile>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<Sensitivity>()).isEmpty)
        #expect(try fresh.fetch(FetchDescriptor<ChildProfileRevision>()).isEmpty)
    }

    @Test func editingTextBumpsTheVersion() throws {
        let (child, familyStore, _, _) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "a", avoid: true)]))
        var d = ChildStore.snapshot(of: profile)
        d.sensitivities[0].text = "b"
        try child.saveChildProfile(d)
        #expect(familyStore.family?.restrictionSetVersion == 2)
    }

    @Test func addingASensitivityBumpsTheVersion() throws {
        let (child, familyStore, _, _) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "a", avoid: true)]))
        var d = ChildStore.snapshot(of: profile)
        d.sensitivities.append(SensitivityDraft(text: "c", avoid: false))
        try child.saveChildProfile(d)
        #expect(familyStore.family?.restrictionSetVersion == 2)
    }

    @Test func anUnknownSensitivityIDThrowsAndRollsBack() throws {
        let (child, familyStore, _, container) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "a", avoid: true), SensitivityDraft(text: "b", avoid: true)]))
        var d = ChildStore.snapshot(of: profile)
        d.sensitivities.removeFirst()
        d.sensitivities.append(SensitivityDraft(id: UUID(), text: "ghost", avoid: true))
        d.nickname = "Changed"
        #expect(throws: StoreError.invalid("sensitivity")) { try child.saveChildProfile(d) }
        let fresh = ModelContext(container)
        #expect(Set(try fresh.fetch(FetchDescriptor<Sensitivity>()).map(\.text)) == ["a", "b"])
        #expect(try fresh.fetch(FetchDescriptor<ChildProfile>()).first?.nickname == "Nickname A")
        #expect(familyStore.family?.restrictionSetVersion == 1)
    }

    @Test func duplicateSensitivityIDsThrow() throws {
        let (child, _, _, container) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "a", avoid: true)]))
        var d = ChildStore.snapshot(of: profile)
        d.sensitivities.append(d.sensitivities[0])
        #expect(throws: StoreError.invalid("sensitivity")) { try child.saveChildProfile(d) }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Sensitivity>()).count == 1)
    }

    @Test func reorderingKeepsTheVersionAndTheSnapshotFollows() throws {
        let (child, familyStore, _, _) = try make()
        let profile = try child.saveChildProfile(draft([SensitivityDraft(text: "a", avoid: true), SensitivityDraft(text: "b", avoid: false),
                                                        SensitivityDraft(text: "c", avoid: true)]))
        var d = ChildStore.snapshot(of: profile)
        #expect(d.sensitivities.map(\.text) == ["a", "b", "c"])
        d.sensitivities.reverse()
        try child.saveChildProfile(d)
        #expect(familyStore.family?.restrictionSetVersion == 1)
        #expect(ChildStore.snapshot(of: profile).sensitivities.map(\.text) == ["c", "b", "a"])
    }
}
