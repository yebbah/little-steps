import Foundation
import SwiftData
import Testing
@testable import LittleSteps

@MainActor
struct GoalStoreTests {
    struct Rig {
        let goals: GoalStore
        let team: CareTeamStore
        let store: StoreContext
        let container: ModelContainer
        let member: CareTeamMember
        let caregiverID: UUID
        let saves: SaveCounter
    }

    final class SaveCounter { var count = 0; var context: ModelContext? }

    private func make() throws -> Rig {
        let counter = SaveCounter()
        let (store, container, _) = StoreContextTests.makeStore(saveAction: { counter.count += 1; try counter.context?.save() })
        counter.context = store.context
        let familyStore = FamilyStore(store)
        try familyStore.createFamily(displayName: "Caregiver A", consentVersion: "1")
        let team = CareTeamStore(store)
        let member = try team.addMember(CareTeamMemberDraft(role: .slp))
        return Rig(goals: GoalStore(store), team: team, store: store, container: container, member: member,
                   caregiverID: try #require(familyStore.currentCaregiver?.id), saves: counter)
    }

    private func d(_ y: Int, _ m: Int, _ day: Int) -> LocalDate { LocalDate(year: y, month: m, day: day) }

    private func careGoal(_ r: Rig, _ text: String, type: GoalType = .narrative, criterion: GoalCriterion? = nil,
                          member: CareTeamMember? = nil) -> GoalDraft {
        GoalDraft(domain: "Communication", text: text, source: .careTeamMember((member ?? r.member).id), type: type, criterion: criterion)
    }

    private func firstPeriod(_ r: Rig) throws -> GoalPeriod {
        try r.goals.startFirstPeriod(for: r.member, start: d(2027, 1, 4), end: d(2027, 3, 28), label: "Term A")
    }

    private func fresh(_ r: Rig) -> ModelContext { ModelContext(r.container) }

    private func expectLatestSnapshotsMatch(_ r: Rig) throws {
        for goal in try r.store.context.fetch(FetchDescriptor<Goal>()) {
            let snap = try #require(try RevisionLog.latestSnapshot(GoalRevision.self, of: goal, as: GoalSnapshot.self, in: r.store))
            #expect(snap == GoalStore.snapshot(of: goal))
        }
    }

    // MARK: Periods

    @Test func firstPeriodIsOpenAndAudited() throws {
        let r = try make()
        let period = try firstPeriod(r)
        #expect(r.goals.openPeriod(for: r.member)?.id == period.id)
        #expect(period.startDate == "2027-01-04" && period.endDate == "2027-03-28" && period.status == .open)
        let kinds = try fresh(r).fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind)
        #expect(kinds.contains(.goalPeriodStarted))
        #expect(throws: StoreError.invalid("open period")) { try firstPeriod(r) }
        #expect(try fresh(r).fetch(FetchDescriptor<GoalPeriod>()).count == 1)
    }

    @Test func badDatesWriteNothing() throws {
        let r = try make()
        #expect(throws: StoreError.invalid("dates")) {
            try r.goals.startFirstPeriod(for: r.member, start: d(2027, 3, 28), end: d(2027, 1, 4))
        }
        #expect(try fresh(r).fetch(FetchDescriptor<GoalPeriod>()).isEmpty)
    }

    // MARK: Goals

    @Test func careTeamGoalIsPrescribedAndConfirmed() throws {
        let r = try make()
        let period = try firstPeriod(r)
        r.saves.count = 0
        let goal = try r.goals.createGoal(careGoal(r, "Says two-word phrases"))
        #expect(r.saves.count == 1)
        #expect(goal.origin == .prescribed && goal.reviewStatus == .confirmed && goal.proposedTo == nil)
        #expect(goal.sourceKind == .careTeamMember && goal.sourceID == r.member.id && goal.periodID == period.id)
        #expect(goal.originalText == "Says two-word phrases" && goal.displayText == goal.originalText)
        let revs = try fresh(r).fetch(FetchDescriptor<GoalRevision>())
        #expect(revs.count == 1 && revs[0].kindRaw == "created")
        #expect(try fresh(r).fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind).contains(.goalCreated))
        try expectLatestSnapshotsMatch(r)
    }

    @Test func parentProposedGoalNeedsProposedTo() throws {
        let r = try make()
        let period = try firstPeriod(r)
        var draft = GoalDraft(domain: "Play", text: "Takes turns", source: .caregiver(r.caregiverID), type: .narrative)
        #expect(throws: StoreError.invalid("proposedTo")) { try r.goals.createGoal(draft) }
        #expect(try fresh(r).fetch(FetchDescriptor<Goal>()).isEmpty)
        draft.proposedTo = r.member.id
        let goal = try r.goals.createGoal(draft)
        #expect(goal.origin == .parentProposed && goal.reviewStatus == .proposed && goal.proposedTo == r.member.id)
        #expect(goal.periodID == period.id)
    }

    @Test func wrongPeriodWritesNothing() throws {
        let r = try make()
        let first = try firstPeriod(r)
        let other = try r.team.addMember(CareTeamMemberDraft(role: .ot))
        var draft = careGoal(r, "A")
        draft.periodID = try r.goals.startFirstPeriod(for: other, start: d(2027, 1, 4), end: d(2027, 3, 28)).id
        #expect(throws: StoreError.invalid("period")) { try r.goals.createGoal(draft) }
        _ = try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27), choices: [:], newGoals: [])
        draft.periodID = first.id // closed now
        #expect(throws: StoreError.invalid("period")) { try r.goals.createGoal(draft) }
        #expect(try fresh(r).fetch(FetchDescriptor<Goal>()).isEmpty)
    }

    @Test func structuredNeedsACriterion() throws {
        let r = try make()
        _ = try firstPeriod(r)
        for criterion in [nil, GoalCriterion(kind: .frequency, target: 0)] {
            #expect(throws: StoreError.invalid("criterion")) {
                try r.goals.createGoal(careGoal(r, "A", type: .structured, criterion: criterion))
            }
        }
        #expect(throws: StoreError.invalid("criterion")) {
            try r.goals.createGoal(careGoal(r, "A", type: .structured, criterion: GoalCriterion(kind: .trials, target: 4, outOf: 3)))
        }
        #expect(try fresh(r).fetch(FetchDescriptor<Goal>()).isEmpty)
        let ok = try r.goals.createGoal(careGoal(r, "A", type: .structured, criterion: GoalCriterion(kind: .trials, target: 4, outOf: 5)))
        #expect(ok.criterionKind == .trials && ok.criterionTarget == 4 && ok.criterionOutOf == 5)
    }

    @Test func criterionKeepsPromptLevelSnapshot() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let level = try #require(r.team.promptLevelChoices().first { $0.ordinal == 3 })
        let goal = try r.goals.createGoal(careGoal(r, "A", type: .structured,
            criterion: GoalCriterion(kind: .frequency, target: 3, promptLevelID: level.id)))
        #expect(goal.criterionPromptLevelID == level.id && goal.criterionPromptLevelOrdinal == 3)
        try r.team.renamePromptLevel(level, label: "Renamed")
        try r.team.retirePromptLevel(level)
        #expect(goal.criterionPromptLevelID == level.id && goal.criterionPromptLevelOrdinal == 3)
        #expect(throws: StoreError.invalid("promptLevel")) {
            try r.goals.createGoal(careGoal(r, "B", type: .structured,
                criterion: GoalCriterion(kind: .frequency, target: 3, promptLevelID: level.id)))
        }
        // An edit that keeps the retired level keeps its snapshot.
        try r.goals.editGoal(goal, GoalEdit(originalText: "A", caregiverText: "A2", domain: "Communication", type: .structured,
            criterion: GoalCriterion(kind: .frequency, target: 4, promptLevelID: level.id)))
        #expect(goal.criterionPromptLevelOrdinal == 3 && goal.criterionTarget == 4)
    }

    @Test func editWritesCaregiverTextAndKeepsOriginal() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let goal = try r.goals.createGoal(careGoal(r, "Original"))
        r.saves.count = 0
        try r.goals.editGoal(goal, GoalEdit(originalText: "Original", caregiverText: "B", domain: "Play", type: .narrative, context: "at home"))
        #expect(r.saves.count == 1)
        #expect(goal.originalText == "Original" && goal.caregiverText == "B" && goal.displayText == "B" && goal.domain == "Play")
        let revs = try fresh(r).fetch(FetchDescriptor<GoalRevision>()).sorted { $0.recordedAt < $1.recordedAt }
        let edited = try #require(revs.first { $0.kindRaw == "edited" })
        let created = try #require(revs.first { $0.kindRaw == "created" })
        #expect(edited.basedOnRevisionID == created.id && goal.latestRevisionID == edited.id)
        try expectLatestSnapshotsMatch(r)

        r.saves.count = 0
        #expect(throws: StoreError.invalid("originalText")) {
            try r.goals.editGoal(goal, GoalEdit(originalText: "Changed", caregiverText: "C", domain: "Play", type: .narrative))
        }
        #expect(goal.caregiverText == "B" && r.saves.count == 0)
        #expect(try fresh(r).fetch(FetchDescriptor<GoalRevision>()).count == 2)
        #expect(try fresh(r).fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind).contains(.goalEdited))
    }

    @Test func reviewStatusMovesForwardForParentProposedOnly() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let goal = try r.goals.createGoal(GoalDraft(domain: "Play", text: "Takes turns", source: .caregiver(r.caregiverID),
                                                    type: .narrative, proposedTo: r.member.id))
        try r.goals.setReviewStatus(goal, .discussed)
        try r.goals.setReviewStatus(goal, .confirmed)
        #expect(goal.reviewStatus == .confirmed)
        #expect(throws: StoreError.invalid("reviewStatus")) { try r.goals.setReviewStatus(goal, .discussed) }
        #expect(throws: StoreError.invalid("reviewStatus")) { try r.goals.setReviewStatus(goal, .confirmed) }
        let careGoal = try r.goals.createGoal(self.careGoal(r, "A"))
        #expect(throws: StoreError.invalid("reviewStatus")) { try r.goals.setReviewStatus(careGoal, .confirmed) }
        let db = fresh(r)
        #expect(try db.fetch(FetchDescriptor<GoalRevision>()).count == 4) // 2 created + 2 status changes
        #expect(try db.fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind).filter { $0 == .goalReviewStatusChanged }.count == 2)
        try expectLatestSnapshotsMatch(r)
    }

    // MARK: Starting a period

    private func setupFour(_ r: Rig) throws -> (GoalPeriod, a: Goal, b: Goal, c: Goal) {
        let p1 = try firstPeriod(r)
        let a = try r.goals.createGoal(careGoal(r, "A"))
        let b = try r.goals.createGoal(careGoal(r, "B"))
        let c = try r.goals.createGoal(careGoal(r, "C"))
        return (p1, a, b, c)
    }

    @Test func startPeriodAppliesEveryChoiceInOneSave() throws {
        let r = try make()
        let (p1, a, b, c) = try setupFour(r)
        r.saves.count = 0
        let p2 = try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27), label: "Term B",
            choices: [a.id: .carriedOver, b.id: .revised(careGoal(r, "B2")), c.id: .retired],
            newGoals: [careGoal(r, "D")])
        #expect(r.saves.count == 1)
        #expect(a.periodID == p2.id && a.pastPeriodIDs == [p1.id] && a.lineage == .carriedOver && !a.isClosed)
        #expect(b.isClosed && !b.retired)
        #expect(c.isClosed && c.retired)
        let all = r.goals.goals(in: p2)
        let b2 = try #require(all.first { $0.originalText == "B2" })
        #expect(b2.revisedFrom == b.id && b2.lineage == .revised && b2.periodID == p2.id)
        let d = try #require(all.first { $0.originalText == "D" })
        #expect(d.revisedFrom == nil && d.lineage == .new)
        #expect(Set(all.map(\.originalText)) == ["A", "B2", "D"])
        #expect(Set(r.goals.goals(in: p1).map(\.originalText)) == ["A", "B", "C"])
        #expect(p1.status == .closed && p2.status == .open && r.goals.openPeriod(for: r.member)?.id == p2.id)
        #expect(r.goals.periods(for: r.member).map(\.id) == [p1.id, p2.id])
        try expectLatestSnapshotsMatch(r)
        let kinds = try fresh(r).fetch(FetchDescriptor<AuditEvent>()).compactMap(\.kind)
        #expect(kinds.filter { $0 == .goalClosed }.count == 2 && kinds.filter { $0 == .goalPeriodStarted }.count == 2)
        // Closed Goals are read-only.
        #expect(throws: StoreError.invalid("closed")) {
            try r.goals.editGoal(b, GoalEdit(originalText: "B", caregiverText: "x", domain: "Communication", type: .narrative))
        }
    }

    @Test func badChoicesWriteNothing() throws {
        let r = try make()
        let (p1, a, b, c) = try setupFour(r)
        let saved = r.saves.count
        let new = d(2027, 4, 5), end = d(2027, 6, 27)
        let all: [UUID: LineageChoice] = [a.id: .carriedOver, b.id: .carriedOver, c.id: .carriedOver]
        var missing = all; missing[c.id] = nil
        var extra = all; extra[UUID()] = .retired
        for choices in [missing, extra] {
            #expect(throws: StoreError.invalid("choices")) {
                try r.goals.startPeriod(for: r.member, start: new, end: end, choices: choices, newGoals: [])
            }
        }
        #expect(throws: StoreError.invalid("start")) {
            try r.goals.startPeriod(for: r.member, start: d(2027, 1, 4), end: end, choices: all, newGoals: [])
        }
        #expect(throws: StoreError.invalid("text")) {
            try r.goals.startPeriod(for: r.member, start: new, end: end, choices: all, newGoals: [careGoal(r, " ")])
        }
        #expect(r.saves.count == saved)
        #expect(try fresh(r).fetch(FetchDescriptor<GoalPeriod>()).count == 1 && p1.status == .open)
        #expect(a.periodID == p1.id && a.pastPeriodIDs.isEmpty)

        // A choice for a closed Goal is rejected.
        _ = try r.goals.startPeriod(for: r.member, start: new, end: end, choices: [a.id: .carriedOver, b.id: .retired, c.id: .retired], newGoals: [])
        #expect(throws: StoreError.invalid("choices")) {
            try r.goals.startPeriod(for: r.member, start: d(2027, 7, 5), end: d(2027, 9, 26),
                                    choices: [a.id: .carriedOver, b.id: .retired], newGoals: [])
        }
    }

    @Test func lineageFollowsRevisedFromOverThreePeriods() throws {
        let r = try make()
        let (_, _, b, _) = try setupFour(r)
        _ = try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27),
            choices: try openChoices(r, revise: b.id, as: "B2"), newGoals: [])
        let b2 = try #require(try fresh(r).fetch(FetchDescriptor<Goal>()).first { $0.originalText == "B2" })
        let live2 = try #require(r.goals.goal(id: b2.id))
        _ = try r.goals.startPeriod(for: r.member, start: d(2027, 7, 5), end: d(2027, 9, 26),
            choices: try openChoices(r, revise: live2.id, as: "B3"), newGoals: [])
        let b3 = try #require(try r.store.context.fetch(FetchDescriptor<Goal>()).first { $0.originalText == "B3" })
        #expect(r.goals.lineage(of: b3).map(\.originalText) == ["B3", "B2", "B"])
        #expect(r.goals.lineage(of: b).map(\.originalText) == ["B"])
    }

    private func openChoices(_ r: Rig, revise id: UUID, as text: String) throws -> [UUID: LineageChoice] {
        let period = try #require(r.goals.openPeriod(for: r.member))
        var choices: [UUID: LineageChoice] = [:]
        for goal in r.goals.goals(in: period) where goal.periodID == period.id && !goal.isClosed {
            choices[goal.id] = goal.id == id ? .revised(careGoal(r, text)) : .carriedOver
        }
        return choices
    }

    @Test func parentProposedGoalFollowsItsMemberAcrossPeriods() throws {
        let r = try make()
        let p1 = try firstPeriod(r)
        let goal = try r.goals.createGoal(GoalDraft(domain: "Play", text: "Takes turns", source: .caregiver(r.caregiverID),
                                                    type: .narrative, proposedTo: r.member.id))
        let p2 = try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27),
            choices: [goal.id: .carriedOver], newGoals: [])
        #expect(goal.periodID == p2.id && goal.pastPeriodIDs == [p1.id] && goal.reviewStatus == .proposed)
        // A new Goal for another member is rejected.
        let other = try r.team.addMember(CareTeamMemberDraft(role: .ot))
        #expect(throws: StoreError.invalid("member")) {
            try r.goals.startPeriod(for: r.member, start: d(2027, 7, 5), end: d(2027, 9, 26),
                                    choices: [goal.id: .carriedOver], newGoals: [careGoal(r, "X", member: other)])
        }
    }

    @Test func deletingTheFamilyRemovesPeriodsGoalsAndRevisions() throws {
        let r = try make()
        let (_, a, b, c) = try setupFour(r)
        _ = try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27),
            choices: [a.id: .carriedOver, b.id: .revised(careGoal(r, "B2")), c.id: .retired], newGoals: [])
        let family = try #require(try r.store.context.fetch(FetchDescriptor<Family>()).first)
        r.store.context.delete(family)
        try r.store.context.save()
        let db = fresh(r)
        #expect(try db.fetch(FetchDescriptor<GoalPeriod>()).isEmpty)
        #expect(try db.fetch(FetchDescriptor<Goal>()).isEmpty)
        #expect(try db.fetch(FetchDescriptor<GoalRevision>()).isEmpty)
    }

    // MARK: Validation and edge cases

    private func counts(_ r: Rig) throws -> (goals: Int, revisions: Int, audits: Int, periods: Int) {
        let db = fresh(r)
        return (try db.fetch(FetchDescriptor<Goal>()).count, try db.fetch(FetchDescriptor<GoalRevision>()).count,
                try db.fetch(FetchDescriptor<AuditEvent>()).count, try db.fetch(FetchDescriptor<GoalPeriod>()).count)
    }

    private func plainEdit(_ goal: Goal, parent: UUID? = nil) -> GoalEdit {
        GoalEdit(originalText: goal.originalText, caregiverText: "", domain: goal.domain, type: .narrative, parentGoalID: parent)
    }

    @Test func unknownParentWritesNothing() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let before = try counts(r)
        var draft = careGoal(r, "A")
        draft.parentGoalID = UUID()
        #expect(throws: StoreError.invalid("parentGoalID")) { try r.goals.createGoal(draft) }
        #expect(try counts(r) == before)
    }

    @Test func parentCannotBeSelfOrFormACycle() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let a = try r.goals.createGoal(careGoal(r, "A"))
        var bDraft = careGoal(r, "B")
        bDraft.parentGoalID = a.id
        let b = try r.goals.createGoal(bDraft)
        let before = try counts(r)
        #expect(throws: StoreError.invalid("parentGoalID")) { try r.goals.editGoal(a, plainEdit(a, parent: a.id)) }
        #expect(throws: StoreError.invalid("parentGoalID")) { try r.goals.editGoal(a, plainEdit(a, parent: b.id)) }
        #expect(a.parentGoalID == nil)
        #expect(try counts(r) == before)
    }

    @Test func aValidParentIsStoredAndSnapshotted() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let a = try r.goals.createGoal(careGoal(r, "A"))
        var bDraft = careGoal(r, "B")
        bDraft.parentGoalID = a.id
        let b = try r.goals.createGoal(bDraft)
        #expect(b.parentGoalID == a.id)
        #expect(GoalStore.snapshot(of: b).parentGoalID == a.id)
        let c = try r.goals.createGoal(careGoal(r, "C"))
        try r.goals.editGoal(c, plainEdit(c, parent: b.id))
        #expect(c.parentGoalID == b.id)
        try expectLatestSnapshotsMatch(r)
    }

    @Test func editComparesTrimmedOriginalText() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let a = try r.goals.createGoal(careGoal(r, "  A  "))
        #expect(a.originalText == "A")
        try r.goals.editGoal(a, GoalEdit(originalText: "  A \n", caregiverText: "A2", domain: "Communication", type: .narrative))
        #expect(a.caregiverText == "A2")
    }

    @Test func startPeriodShortensAnOverlappedOldPeriod() throws {
        let r = try make()
        let p1 = try firstPeriod(r) // ends 2027-03-28
        _ = try r.goals.startPeriod(for: r.member, start: d(2027, 3, 15), end: d(2027, 6, 27), choices: [:], newGoals: [])
        #expect(p1.endDate == "2027-03-14" && p1.status == .closed)

        let r2 = try make()
        let q1 = try firstPeriod(r2)
        _ = try r2.goals.startPeriod(for: r2.member, start: d(2027, 4, 5), end: d(2027, 6, 27), choices: [:], newGoals: [])
        #expect(q1.endDate == "2027-03-28")
    }

    @Test func startPeriodBadDatesOrNoOpenPeriodWriteNothing() throws {
        let r = try make()
        #expect(throws: StoreError.invalid("no open period")) {
            try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27), choices: [:], newGoals: [])
        }
        let p1 = try firstPeriod(r)
        let before = try counts(r)
        #expect(throws: StoreError.invalid("dates")) {
            try r.goals.startPeriod(for: r.member, start: d(2027, 6, 27), end: d(2027, 4, 5), choices: [:], newGoals: [])
        }
        #expect(try counts(r) == before && p1.status == .open)
    }

    @Test func unknownSourceOrProposedToWritesNothing() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let before = try counts(r)
        let badSource = GoalDraft(domain: "Play", text: "A", source: .careTeamMember(UUID()), type: .narrative)
        #expect(throws: StoreError.invalid("source")) { try r.goals.createGoal(badSource) }
        let badTo = GoalDraft(domain: "Play", text: "A", source: .caregiver(r.caregiverID), type: .narrative, proposedTo: UUID())
        #expect(throws: StoreError.invalid("proposedTo")) { try r.goals.createGoal(badTo) }
        let badCaregiver = GoalDraft(domain: "Play", text: "A", source: .caregiver(UUID()), type: .narrative, proposedTo: r.member.id)
        #expect(throws: StoreError.invalid("source")) { try r.goals.createGoal(badCaregiver) }
        #expect(try counts(r) == before)
    }

    @Test func blankDomainWritesNothing() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let before = try counts(r)
        var draft = careGoal(r, "A")
        draft.domain = "  "
        #expect(throws: StoreError.invalid("domain")) { try r.goals.createGoal(draft) }
        #expect(try counts(r) == before)
    }

    @Test func startPeriodRejectsBadDraftsAndKeepsTheOldPeriodOpen() throws {
        let r = try make()
        let (p1, a, _, _) = try setupFour(r)
        let before = try counts(r)
        let level = try #require(r.team.promptLevelChoices().first)
        try r.team.retirePromptLevel(level)
        let afterRetire = try counts(r)
        let others: [UUID: LineageChoice] = try r.goals.goals(in: p1).reduce(into: [:]) { $0[$1.id] = .carriedOver }
        func choices(_ draft: GoalDraft) -> [UUID: LineageChoice] {
            var c = others
            c[a.id] = .revised(draft)
            return c
        }
        var withPeriod = careGoal(r, "A2")
        withPeriod.periodID = p1.id
        let retiredLevel = careGoal(r, "A2", type: .structured, criterion: GoalCriterion(kind: .frequency, target: 2, promptLevelID: level.id))
        let badCriterion = careGoal(r, "A2", type: .structured, criterion: GoalCriterion(kind: .frequency, target: 0))
        let cases: [(GoalDraft, String)] = [(withPeriod, "period"), (retiredLevel, "promptLevel"), (badCriterion, "criterion")]
        for (draft, reason) in cases {
            #expect(throws: StoreError.invalid(reason)) {
                try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27), choices: choices(draft), newGoals: [])
            }
        }
        #expect(try counts(r) == afterRetire && before.goals == afterRetire.goals)
        #expect(p1.status == .open && a.periodID == p1.id && !a.isClosed)
    }

    @Test func closedGoalsAreReadOnly() throws {
        let r = try make()
        let (_, a, b, c) = try setupFour(r)
        _ = try r.goals.startPeriod(for: r.member, start: d(2027, 4, 5), end: d(2027, 6, 27),
                                    choices: [a.id: .carriedOver, b.id: .carriedOver, c.id: .retired], newGoals: [])
        let before = try counts(r)
        #expect(c.retired && c.isClosed)
        #expect(throws: StoreError.invalid("closed")) { try r.goals.editGoal(c, plainEdit(c)) }
        #expect(throws: StoreError.invalid("closed")) { try r.goals.setReviewStatus(c, .confirmed) }
        #expect(try counts(r) == before)
    }

    @Test func reviewStatusMayJumpFromProposedToConfirmed() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let goal = try r.goals.createGoal(GoalDraft(domain: "Play", text: "Takes turns", source: .caregiver(r.caregiverID),
                                                    type: .narrative, proposedTo: r.member.id))
        try r.goals.setReviewStatus(goal, .confirmed)
        #expect(goal.reviewStatus == .confirmed)
        try expectLatestSnapshotsMatch(r)
    }

    @Test func nonTrialsCriterionStoresNoOutOfAndNarrativeStoresNone() throws {
        let r = try make()
        _ = try firstPeriod(r)
        let timed = try r.goals.createGoal(careGoal(r, "A", type: .structured, criterion: GoalCriterion(kind: .duration, target: 5, outOf: 9)))
        #expect(timed.criterionKind == .duration && timed.criterionTarget == 5 && timed.criterionOutOf == 0)
        let story = try r.goals.createGoal(careGoal(r, "B", type: .narrative, criterion: GoalCriterion(kind: .frequency, target: 3)))
        #expect(story.criterionKindRaw.isEmpty && story.criterionTarget == 0 && story.criterionOutOf == 0 && story.criterionPromptLevelID == nil)
    }
}
