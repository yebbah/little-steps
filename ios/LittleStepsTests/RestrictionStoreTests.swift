import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct RestrictionStoreTests {
    struct Rig {
        let goals: GoalStore
        let child: ChildStore
        let store: StoreContext
        let container: ModelContainer
        let family: Family
        let member: CareTeamMember
        let caregiverID: UUID
        let goalA: Goal
        let goalB: Goal
        let saves: GoalStoreTests.SaveCounter
    }

    private func make() throws -> Rig {
        let counter = GoalStoreTests.SaveCounter()
        let (store, container, _) = StoreContextTests.makeStore(saveAction: { counter.count += 1; try counter.context?.save() })
        counter.context = store.context
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        let member = try CareTeamStore(store).addMember(CareTeamMemberDraft(role: .slp))
        let goals = GoalStore(store)
        _ = try goals.startFirstPeriod(for: member, start: LocalDate(year: 2027, month: 1, day: 4), end: LocalDate(year: 2027, month: 3, day: 28))
        let a = try goals.createGoal(GoalDraft(domain: "Communication", text: "Goal A", source: .careTeamMember(member.id), type: .narrative))
        let b = try goals.createGoal(GoalDraft(domain: "Play", text: "Goal B", source: .careTeamMember(member.id), type: .narrative))
        return Rig(goals: goals, child: ChildStore(store), store: store, container: container, family: try #require(familyStore.family),
                   member: member, caregiverID: try #require(familyStore.currentCaregiver?.id), goalA: a, goalB: b, saves: counter)
    }

    private func fresh(_ r: Rig) -> ModelContext { ModelContext(r.container) }

    private func restriction(_ r: Rig, _ text: String = "No flashcards", goals: [Goal] = [], terms: [String] = []) throws -> Restriction {
        try r.goals.createRestriction(RestrictionDraft(text: text, source: .careTeamMember(r.member.id), goalIDs: goals.map(\.id), avoidTerms: terms))
    }

    // MARK: Restrictions

    @Test func restrictionCreatedIsPrescribedRevisionedAndBumpsVersion() throws {
        let r = try make()
        let before = r.family.restrictionSetVersion
        r.saves.count = 0
        let made = try restriction(r, goals: [r.goalA])
        #expect(r.saves.count == 1)
        #expect(made.origin == .prescribed && made.sourceKind == .careTeamMember && made.sourceID == r.member.id)
        #expect(made.goalIDs == [r.goalA.id] && !made.isRetired)
        #expect(r.family.restrictionSetVersion == before + 1)
        let revs = try fresh(r).fetch(FetchDescriptor<RestrictionRevision>())
        #expect(revs.count == 1 && revs[0].kindRaw == "created" && revs[0].aggregateID == made.id && revs[0].caregiverID == r.caregiverID)
        let snap = try #require(try RevisionLog.latestSnapshot(RestrictionRevision.self, of: made, as: RestrictionSnapshot.self, in: r.store))
        #expect(snap == GoalStore.snapshot(of: made))
        let event = try #require(try fresh(r).fetch(FetchDescriptor<AuditEvent>()).first { $0.kind == .restrictionSaved })
        #expect(event.subjectID == made.id)
    }

    @Test func familyLevelRestrictionHasNoGoals() throws {
        let r = try make()
        let made = try restriction(r)
        #expect(made.goalIDs.isEmpty)
        #expect(try r.goals.restrictions(for: nil).map(\.id) == [made.id])
        #expect(try r.goals.restrictions(for: r.goalA).isEmpty)
    }

    @Test func aCaregiverCannotBeARestrictionSource() throws {
        let r = try make()
        let before = r.family.restrictionSetVersion
        #expect(throws: StoreError.invalid("source")) {
            try r.goals.createRestriction(RestrictionDraft(text: "No bubbles", source: .caregiver(r.caregiverID)))
        }
        #expect(try fresh(r).fetch(FetchDescriptor<Restriction>()).isEmpty)
        #expect(r.family.restrictionSetVersion == before)
    }

    @Test func badAttachWritesNothing() throws {
        let r = try make()
        #expect(throws: StoreError.invalid("goals")) {
            try r.goals.createRestriction(RestrictionDraft(text: "x", source: .careTeamMember(r.member.id), goalIDs: [UUID()]))
        }
        _ = try restriction(r, goals: [r.goalA])
        #expect(try fresh(r).fetch(FetchDescriptor<Restriction>()).count == 1)
        // A closed Goal.
        let period = try #require(r.goals.openPeriod(for: r.member))
        _ = try r.goals.startPeriod(for: r.member, start: LocalDate(year: 2027, month: 4, day: 5), end: LocalDate(year: 2027, month: 6, day: 27),
                                    choices: [r.goalA.id: .retired, r.goalB.id: .carriedOver], newGoals: [])
        #expect(period.status == .closed && r.goalA.isClosed)
        #expect(throws: StoreError.invalid("goals")) { try restriction(r, "No bubbles", goals: [r.goalA]) }
        #expect(try fresh(r).fetch(FetchDescriptor<Restriction>()).count == 1)
    }

    @Test func editWritesRevisionAndBumpsVersionOnce() throws {
        let r = try make()
        let made = try restriction(r, goals: [r.goalA])
        let before = r.family.restrictionSetVersion
        r.saves.count = 0
        try r.goals.editRestriction(made, RestrictionEdit(originalText: " No flashcards ", caregiverText: "  No flashcards at all ",
                                                          goalIDs: [r.goalA.id, r.goalB.id], avoidTerms: ["card", " ", "card", "deck"]))
        #expect(r.saves.count == 1)
        #expect(made.caregiverText == "No flashcards at all" && made.originalText == "No flashcards")
        #expect(made.avoidTerms == ["card", "deck"] && made.goalIDs == [r.goalA.id, r.goalB.id])
        #expect(r.family.restrictionSetVersion == before + 1)
        let revs = try fresh(r).fetch(FetchDescriptor<RestrictionRevision>()).sorted { $0.recordedAt < $1.recordedAt }
        #expect(revs.count == 2 && revs.contains { $0.kindRaw == "edited" && $0.basedOnRevisionID != nil })
        #expect(try RevisionLog.latestSnapshot(RestrictionRevision.self, of: made, as: RestrictionSnapshot.self, in: r.store) == GoalStore.snapshot(of: made))
    }

    @Test func changedOriginalTextIsInvalid() throws {
        let r = try make()
        let made = try restriction(r)
        let before = r.family.restrictionSetVersion
        #expect(throws: StoreError.invalid("originalText")) {
            try r.goals.editRestriction(made, RestrictionEdit(originalText: "No cards", caregiverText: "", goalIDs: [], avoidTerms: []))
        }
        #expect(made.originalText == "No flashcards" && r.family.restrictionSetVersion == before)
        #expect(try fresh(r).fetch(FetchDescriptor<RestrictionRevision>()).count == 1)
    }

    @Test func retireLeavesTheSetAndBumpsVersion() throws {
        let r = try make()
        let made = try restriction(r)
        let before = r.family.restrictionSetVersion
        try r.goals.retireRestriction(made)
        #expect(made.isRetired && made.retiredAt != nil)
        #expect(r.family.restrictionSetVersion == before + 1)
        #expect(try r.goals.restrictionSet().entries.isEmpty)
        #expect(try r.goals.restrictions(for: nil).count == 1)
        #expect(try fresh(r).fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind).contains(.restrictionRetired))
        #expect(throws: StoreError.invalid("retired")) { try r.goals.retireRestriction(made) }
        #expect(throws: StoreError.invalid("retired")) {
            try r.goals.editRestriction(made, RestrictionEdit(originalText: "No flashcards", caregiverText: "x", goalIDs: [], avoidTerms: []))
        }
        #expect(r.family.restrictionSetVersion == before + 1)
    }

    @Test func anUnknownMemberSourceIsInvalidAndLeavesTheVersion() throws {
        let r = try make()
        let before = r.family.restrictionSetVersion
        #expect(throws: StoreError.invalid("source")) {
            try r.goals.createRestriction(RestrictionDraft(text: "No bubbles", source: .careTeamMember(UUID())))
        }
        #expect(r.family.restrictionSetVersion == before)
        #expect(try fresh(r).fetch(FetchDescriptor<Restriction>()).isEmpty && fresh(r).fetch(FetchDescriptor<RestrictionRevision>()).isEmpty)
    }

    /// Closes Goal A (retired) and carries Goal B over, so only B is open.
    private func closeGoalA(_ r: Rig) throws {
        _ = try r.goals.startPeriod(for: r.member, start: LocalDate(year: 2027, month: 4, day: 5), end: LocalDate(year: 2027, month: 6, day: 27),
                                    choices: [r.goalA.id: .retired, r.goalB.id: .carriedOver], newGoals: [])
    }

    @Test func aRestrictionEditAttachingAClosedOrUnknownGoalWritesNothing() throws {
        let r = try make()
        let made = try restriction(r, goals: [r.goalB])
        try closeGoalA(r)
        let before = r.family.restrictionSetVersion
        for bad in [r.goalA.id, UUID()] {
            #expect(throws: StoreError.invalid("goals")) {
                try r.goals.editRestriction(made, RestrictionEdit(originalText: "No flashcards", caregiverText: "x", goalIDs: [r.goalB.id, bad], avoidTerms: ["t"]))
            }
        }
        #expect(made.caregiverText == "" && made.goalIDs == [r.goalB.id] && made.avoidTerms.isEmpty)
        #expect(r.family.restrictionSetVersion == before)
        #expect(try fresh(r).fetch(FetchDescriptor<RestrictionRevision>()).count == 1)
    }

    @Test func aRestrictionEditKeepingAGoalThatClosedSince() throws {
        let r = try make()
        let made = try restriction(r, goals: [r.goalA, r.goalB])
        try closeGoalA(r)
        try r.goals.editRestriction(made, RestrictionEdit(originalText: "No flashcards", caregiverText: "x", goalIDs: [r.goalA.id, r.goalB.id], avoidTerms: []))
        #expect(made.caregiverText == "x" && made.goalIDs == [r.goalA.id, r.goalB.id])
    }

    @Test func aStrategyEditAttachingAClosedOrUnknownGoalWritesNothing() throws {
        let r = try make()
        let made = try r.goals.createStrategy(StrategyDraft(text: "Wait", source: .careTeamMember(r.member.id), goalIDs: [r.goalB.id]))
        try closeGoalA(r)
        for bad in [r.goalA.id, UUID()] {
            #expect(throws: StoreError.invalid("goals")) {
                try r.goals.editStrategy(made, StrategyEdit(originalText: "Wait", caregiverText: "x", goalIDs: [r.goalB.id, bad]))
            }
        }
        #expect(made.caregiverText == "" && made.goalIDs == [r.goalB.id])
        #expect(try fresh(r).fetch(FetchDescriptor<StrategyRevision>()).count == 1)
    }

    @Test func aStrategyEditKeepingAGoalThatClosedSince() throws {
        let r = try make()
        let made = try r.goals.createStrategy(StrategyDraft(text: "Wait", source: .careTeamMember(r.member.id), goalIDs: [r.goalA.id, r.goalB.id]))
        try closeGoalA(r)
        try r.goals.editStrategy(made, StrategyEdit(originalText: "Wait", caregiverText: "x", goalIDs: [r.goalA.id, r.goalB.id]))
        #expect(made.caregiverText == "x")
    }

    @Test func restrictionsForGoalIncludeRetiredOnes() throws {
        let r = try make()
        let live = try restriction(r, "No timers", goals: [r.goalA])
        let retired = try restriction(r, "No bubbles", goals: [r.goalA])
        try r.goals.retireRestriction(retired)
        let found = try r.goals.restrictions(for: r.goalA)
        #expect(Set(found.map(\.id)) == [live.id, retired.id])
        #expect(found.first { $0.id == retired.id }?.isRetired == true)
    }

    // MARK: Strategies

    @Test func strategyFromACaregiverIsParentProposedAndLeavesTheVersion() throws {
        let r = try make()
        let before = r.family.restrictionSetVersion
        r.saves.count = 0
        let made = try r.goals.createStrategy(StrategyDraft(text: "Model the word first", source: .caregiver(r.caregiverID),
                                                            goalIDs: [r.goalA.id, r.goalB.id, r.goalA.id]))
        #expect(r.saves.count == 1)
        #expect(made.origin == .parentProposed && made.sourceKind == .caregiver && made.goalIDs == [r.goalA.id, r.goalB.id])
        #expect(r.family.restrictionSetVersion == before)
        #expect(try fresh(r).fetch(FetchDescriptor<StrategyRevision>()).count == 1)
        #expect(try RevisionLog.latestSnapshot(StrategyRevision.self, of: made, as: StrategySnapshot.self, in: r.store) == GoalStore.snapshot(of: made))
        #expect(try r.goals.strategies(for: r.goalB).map(\.id) == [made.id])
        #expect(try fresh(r).fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind).contains(.strategySaved))
    }

    @Test func strategyFromAMemberIsPrescribed() throws {
        let r = try make()
        let made = try r.goals.createStrategy(StrategyDraft(text: "Wait five seconds", source: .careTeamMember(r.member.id), goalIDs: [r.goalA.id]))
        #expect(made.origin == .prescribed && made.sourceKind == .careTeamMember)
    }

    @Test func strategyNeedsGoalsAndOpenGoals() throws {
        let r = try make()
        #expect(throws: StoreError.invalid("goals")) {
            try r.goals.createStrategy(StrategyDraft(text: "x", source: .caregiver(r.caregiverID), goalIDs: []))
        }
        #expect(throws: StoreError.invalid("goals")) {
            try r.goals.createStrategy(StrategyDraft(text: "x", source: .caregiver(r.caregiverID), goalIDs: [UUID()]))
        }
        #expect(throws: StoreError.invalid("text")) {
            try r.goals.createStrategy(StrategyDraft(text: "  ", source: .caregiver(r.caregiverID), goalIDs: [r.goalA.id]))
        }
        #expect(throws: StoreError.invalid("source")) {
            try r.goals.createStrategy(StrategyDraft(text: "x", source: .careTeamMember(UUID()), goalIDs: [r.goalA.id]))
        }
        #expect(try fresh(r).fetch(FetchDescriptor<Strategy>()).isEmpty)
    }

    @Test func strategyEditKeepsOriginalAndDoesNotBumpVersion() throws {
        let r = try make()
        let made = try r.goals.createStrategy(StrategyDraft(text: "Wait five seconds", source: .careTeamMember(r.member.id), goalIDs: [r.goalA.id]))
        let before = r.family.restrictionSetVersion
        try r.goals.editStrategy(made, StrategyEdit(originalText: "Wait five seconds", caregiverText: "Wait, then ask", goalIDs: [r.goalA.id, r.goalB.id]))
        #expect(made.originalText == "Wait five seconds" && made.displayText == "Wait, then ask" && made.goalIDs.count == 2)
        #expect(r.family.restrictionSetVersion == before)
        #expect(try fresh(r).fetch(FetchDescriptor<StrategyRevision>()).count == 2)
        #expect(throws: StoreError.invalid("originalText")) {
            try r.goals.editStrategy(made, StrategyEdit(originalText: "Other", caregiverText: "", goalIDs: [r.goalA.id]))
        }
        #expect(throws: StoreError.invalid("goals")) {
            try r.goals.editStrategy(made, StrategyEdit(originalText: "Wait five seconds", caregiverText: "", goalIDs: []))
        }
    }

    // MARK: The set

    @Test func theSetHoldsLiveRestrictionsAndAvoidSensitivitiesOnly() throws {
        let r = try make()
        let family = try restriction(r, "No timers", terms: ["clock"])
        let forA = try restriction(r, "No flashcards", goals: [r.goalA])
        let gone = try restriction(r, "No bubbles")
        try r.goals.retireRestriction(gone)
        try r.child.saveChildProfile(ChildProfileDraft(nickname: "Nickname A", sensitivities: [
            SensitivityDraft(text: "loud noises", avoid: true), SensitivityDraft(text: "hats", avoid: false)]))
        let set = try r.goals.restrictionSet()
        #expect(set.version == r.family.restrictionSetVersion)
        #expect(set.entries.map(\.kind) == [.restriction, .restriction, .sensitivity])
        // Equal timestamps under the fixed test clock, so look entries up by ID.
        let one = try #require(set.entries.first { $0.id == family.id })
        #expect(one.avoidTerms == ["clock"] && one.goalIDs.isEmpty)
        #expect(set.entries.first { $0.id == forA.id }?.goalIDs == [r.goalA.id])
        #expect(!set.entries.contains { $0.id == gone.id })
        #expect(set.entries[2].texts == ["loud noises"] && set.entries[2].goalIDs.isEmpty)
    }

    @Test func theSetIncludesCaregiverWording() throws {
        let r = try make()
        let made = try restriction(r, "No flashcards")
        try r.goals.editRestriction(made, RestrictionEdit(originalText: "No flashcards", caregiverText: "No picture cards", goalIDs: [], avoidTerms: []))
        #expect(try r.goals.restrictionSet().entries[0].texts == ["No flashcards", "No picture cards"])
    }

    @Test func theSetReadsLiveWhenASensitivityToggles() throws {
        let r = try make()
        let profile = try r.child.saveChildProfile(ChildProfileDraft(nickname: "Nickname A", sensitivities: [SensitivityDraft(text: "sticky textures", avoid: false)]))
        let first = try r.goals.restrictionSet()
        #expect(first.entries.isEmpty)
        let id = try #require(profile.sensitivities.first?.id)
        try r.child.saveChildProfile(ChildProfileDraft(nickname: "Nickname A", sensitivities: [SensitivityDraft(id: id, text: "sticky textures", avoid: true)]))
        let second = try r.goals.restrictionSet()
        #expect(second.version == first.version + 1 && second.entries.map(\.id) == [id])
        let result = GuardrailResult(version: first.version, decisions: [])
        #expect(!result.isValid(for: second))
    }

    @Test func theSetThrowsWithoutAFamily() throws {
        let (store, _, _) = StoreContextTests.makeStore()
        #expect(throws: StoreError.noFamily) { try GoalStore(store).restrictionSet() }
    }

    @Test func deletingTheFamilyLeavesNoStrategiesRestrictionsOrRevisions() throws {
        let r = try make()
        let made = try restriction(r, goals: [r.goalA])
        try r.goals.editRestriction(made, RestrictionEdit(originalText: "No flashcards", caregiverText: "x", goalIDs: [r.goalA.id], avoidTerms: []))
        _ = try r.goals.createStrategy(StrategyDraft(text: "Wait", source: .careTeamMember(r.member.id), goalIDs: [r.goalA.id]))
        r.store.context.delete(r.family)
        try r.store.context.save()
        let context = fresh(r)
        #expect(try context.fetch(FetchDescriptor<Strategy>()).isEmpty && context.fetch(FetchDescriptor<Restriction>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<StrategyRevision>()).isEmpty && context.fetch(FetchDescriptor<RestrictionRevision>()).isEmpty)
    }
}
