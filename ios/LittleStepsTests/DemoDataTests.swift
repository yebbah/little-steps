#if DEBUG
import Foundation
import SwiftData
import Testing
@testable import LittleSteps

/// The Debug-only demo Family (Story 27.6): what `DemoData.load` writes, that it stays apart from the real
/// store and defaults, and what the Guardrail does with the demo set.
@MainActor
struct DemoDataTests {
    struct Rig {
        let family: FamilyStore
        let child: ChildStore
        let team: CareTeamStore
        let goals: GoalStore
        let store: StoreContext
        let defaults: UserDefaults
        let library: ContentLibrary
        let loaded: DemoData.Loaded
    }

    private func make() throws -> Rig {
        let (store, _, defaults) = StoreContextTests.makeStore()
        let goals = GoalStore(store)
        let rig = (FamilyStore(store), ChildStore(store), CareTeamStore(store))
        let loaded = try DemoData.load(family: rig.0, child: rig.1, careTeam: rig.2, goals: goals,
                                       today: LocalDate(year: 2027, month: 1, day: 4))
        let library = ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { try goals.restrictionSet() })
        return Rig(family: rig.0, child: rig.1, team: rig.2, goals: goals, store: store, defaults: defaults,
                   library: library, loaded: loaded)
    }

    private func count<T: PersistentModel>(_ type: T.Type, _ r: Rig) throws -> Int {
        try r.store.context.fetch(FetchDescriptor<T>()).count
    }

    // MARK: Content

    @Test func theFamilyAndCaregiver() throws {
        let r = try make()
        #expect(try count(Family.self, r) == 1)
        #expect(try count(Caregiver.self, r) == 1)
        #expect(r.family.currentCaregiver?.displayName == "Demo caregiver")
        #expect(r.family.family?.consentVersion == "1")
    }

    @Test func theChildProfile() throws {
        let r = try make()
        let profile = try #require(r.child.profile)
        #expect(profile.nickname == "Sunny")
        #expect(profile.ageBand == "5 to 6 years")
        #expect(!profile.interests.isEmpty && !profile.materials.isEmpty && !profile.engagementNotes.isEmpty)
        let sensitivities = profile.sensitivities.sorted { $0.ordinal < $1.ordinal }
        #expect(sensitivities.map(\.text) == ["Loud sudden noises", "Prefers soft lighting"])
        #expect(sensitivities.map(\.avoid) == [true, false])
    }

    @Test func theCareTeamHasTwoMembersWithTheirOwnTerms() throws {
        let r = try make()
        let members = r.team.members
        #expect(members.count == 2)
        let therapist = r.loaded.therapist, teacher = r.loaded.teacher
        #expect(therapist.role == .slp && therapist.careSetting == .clinic)
        #expect(teacher.role == .earlyInterventionTeacher && teacher.careSetting == .school)
        #expect(r.team.terms(for: therapist, includeRetired: false).map(\.label) == ["Not started", "Emerging", "Practising", "Achieved"])
        #expect(r.team.terms(for: teacher, includeRetired: false).map(\.label) == ["Introduced", "With support", "On their own", "Mastered"])
        // The copied defaults are retired, not deleted.
        #expect(r.team.terms(for: therapist, includeRetired: true).count == 8)
        #expect(r.team.terms(for: teacher, includeRetired: true).count == 8)
        let model = try #require(r.team.promptLevelChoices().first { $0.label == "Model" })
        let verbal = try #require(r.team.promptLevelChoices().first { $0.label == "Verbal" })
        #expect(r.team.label(of: model, for: therapist) == "Show them first")
        #expect(r.team.label(of: verbal, for: therapist) == "Word or hint")
        #expect(r.team.label(of: model, for: teacher) == "Model")
    }

    @Test func theGoals() throws {
        let r = try make()
        let period = try #require(r.goals.openPeriod(for: r.loaded.therapist))
        #expect(r.goals.periods(for: r.loaded.therapist).count == 1)
        #expect(r.goals.openPeriod(for: r.loaded.teacher) == nil)
        let all = r.goals.goals(in: period)
        #expect(all.count == 3)

        let structured = r.loaded.communicationGoal
        #expect(structured.domain == "Communication" && structured.type == .structured)
        #expect(structured.displayText == "Asks for a favourite item using a word or a sign")
        #expect(structured.criterionKind == .trials && structured.criterionTarget == 4 && structured.criterionOutOf == 5)
        let verbal = try #require(r.team.promptLevelChoices().first { $0.label == "Verbal" })
        #expect(structured.criterionPromptLevelID == verbal.id)
        #expect(structured.origin == .prescribed && structured.reviewStatus == .confirmed)

        let narrative = r.loaded.jointAttentionGoal
        #expect(narrative.domain == "Joint attention" && narrative.type == .narrative)
        #expect(narrative.displayText == "Shares attention with a caregiver during a picture book")

        let proposed = r.loaded.proposedGoal
        #expect(proposed.domain == "Motor and imitation")
        #expect(proposed.displayText == "Copies simple actions during songs")
        #expect(proposed.origin == .parentProposed && proposed.reviewStatus == .proposed)
        #expect(proposed.proposedTo == r.loaded.therapist.id)
        #expect(proposed.sourceID == r.family.currentCaregiver?.id)
    }

    @Test func theStrategiesAndRestrictions() throws {
        let r = try make()
        let strategies = try r.store.context.fetch(FetchDescriptor<Strategy>()).map(\.displayText).sorted()
        #expect(strategies == ["Sit face to face, at eye level", "Wait a few seconds before offering a prompt"])

        let familyLevel = try r.goals.restrictions(for: nil)
        #expect(familyLevel.map(\.displayText) == ["No hand-over-hand prompting"])
        #expect(familyLevel.first?.avoidTerms == ["hand over hand"])
        let goalLevel = try r.goals.restrictions(for: r.loaded.jointAttentionGoal)
        #expect(goalLevel.map(\.displayText) == ["No bubbles"])
        #expect(try count(Restriction.self, r) == 2)
    }

    @Test func everythingGoesThroughTheStoresWithAttribution() throws {
        let r = try make()
        // Every content aggregate has a revision from the demo Caregiver, which only the write path makes.
        let caregiverID = try #require(r.family.currentCaregiver?.id)
        for revision in try r.store.context.fetch(FetchDescriptor<GoalRevision>()) { #expect(revision.caregiverID == caregiverID) }
        #expect(try count(GoalRevision.self, r) == 3)
        #expect(try count(RestrictionRevision.self, r) == 2)
        #expect(try count(StrategyRevision.self, r) == 2)
        #expect(try count(ChildProfileRevision.self, r) == 1)
        #expect(try count(CareTeamMemberRevision.self, r) == 2)
        #expect(r.family.family?.restrictionSetVersion == 3, "two Restrictions and the avoid sensitivity")
    }

    @Test func loadingTwiceIsRefused() throws {
        let r = try make()
        #expect(throws: StoreError.familyExists) {
            try DemoData.load(family: r.family, child: r.child, careTeam: r.team, goals: r.goals)
        }
        #expect(try count(Family.self, r) == 1)
    }

    @Test func demoTextIsInventedAndPassesTheTone() throws {
        let r = try make()
        var texts = ["Demo caregiver", DemoData.prescribedSample.text]
        let profile = try #require(r.child.profile)
        texts += [profile.nickname, profile.ageBand, profile.engagementNotes] + profile.interests + profile.materials
        texts += profile.sensitivities.map(\.text)
        texts += try r.store.context.fetch(FetchDescriptor<Goal>()).map(\.displayText)
        texts += try r.store.context.fetch(FetchDescriptor<Strategy>()).map(\.displayText)
        texts += try r.store.context.fetch(FetchDescriptor<Restriction>()).map(\.displayText)
        texts += try r.store.context.fetch(FetchDescriptor<StatusVocabularyTerm>()).filter { $0.retiredAt == nil && $0.memberID != nil }.map(\.label)
        for text in texts { #expect(Tone.bannedPhrases(in: text).isEmpty, "\"\(text)\" has \(Tone.bannedPhrases(in: text))") }
    }

    // MARK: Isolation

    @Test func demoModeIsInMemoryWithThrowawayDefaults() {
        // `LittleStepsApp.init` takes its container and defaults from `DemoData.environment(for:)`.
        let env = DemoData.environment(for: LaunchOptions(arguments: ["app", "-demo-data"]))
        #expect(env.inMemory)
        #expect(env.defaults !== UserDefaults.standard)
        let container = LittleStepsApp.makeContainer(inMemory: env.inMemory)
        let inMemory = container.configurations.map(\.isStoredInMemoryOnly)
        #expect(!inMemory.isEmpty && !inMemory.contains(false))
    }

    @Test func withoutDemoDataTheChoiceFollowsInMemoryStoreAndTheStandardDefaults() {
        let plain = DemoData.environment(for: LaunchOptions(arguments: ["app"]))
        #expect(!plain.inMemory)
        #expect(plain.defaults === UserDefaults.standard)
        let memory = DemoData.environment(for: LaunchOptions(arguments: ["app", "-inMemoryStore"]))
        #expect(memory.inMemory)
        #expect(memory.defaults === UserDefaults.standard)
    }

    @Test func loadLeavesTheStandardDefaultsAlone() throws {
        let key = Prefs.localCaregiverID
        let before = UserDefaults.standard.string(forKey: key)
        let r = try make()
        #expect(UserDefaults.standard.string(forKey: key) == before)
        // The demo Caregiver is remembered in the throwaway suite instead.
        #expect(r.defaults.string(forKey: key) == r.family.currentCaregiver?.id.uuidString)
        #expect(r.defaults.string(forKey: key) != before)
    }

    @Test func eachThrowawaySuiteIsFreshAndNotTheStandardOne() {
        let a = DemoData.makeDefaults(), b = DemoData.makeDefaults()
        a.set("x", forKey: Prefs.localCaregiverID)
        #expect(b.string(forKey: Prefs.localCaregiverID) == nil)
        #expect(a !== UserDefaults.standard)
    }

    // MARK: Guardrail

    private func slugs(_ r: Rig, _ scope: GuardrailScope) -> Set<String> {
        Set(r.library.activities(scope: scope).map(\.slug))
    }

    @Test func theGuardrailDropsPerScope() throws {
        let r = try make()
        let all = Set(r.library.unfilteredContent.activities.map(\.slug))
        #expect(all.contains("bubble-watching"))
        // Family scope: the Goal Restriction does not apply, so Bubble watching stays.
        #expect(slugs(r, .family).contains("bubble-watching"))
        // Joint attention Goal scope: "No bubbles" drops it.
        let scope = GuardrailScope.goal(r.loaded.jointAttentionGoal.id)
        let kept = slugs(r, scope)
        #expect(!kept.contains("bubble-watching"))
        #expect(kept.isSubset(of: all) && kept.count < all.count)
        // The other Goals are not affected by it.
        #expect(slugs(r, .goal(r.loaded.communicationGoal.id)).contains("bubble-watching"))
        // Nothing in the library reads "hand over hand", so that Family Restriction drops nothing.
        #expect(slugs(r, .family) == all)
    }

    @Test func thePrescribedSampleIsKeptAndFlaggedUnderTheJointAttentionGoal() throws {
        let r = try make()
        let set = try r.goals.restrictionSet()
        let item = DemoData.prescribedSample
        #expect(item.origin == .prescribed && item.text == "Blow bubbles together")

        let flagged = try #require(Guardrail.check([item], restrictions: set, scope: .goal(r.loaded.jointAttentionGoal.id)).first)
        #expect(flagged.outcome == .keep)
        #expect(flagged.flags == [.restrictionConflict])
        #expect(flagged.matchedEntryIDs.count == 1)

        let family = try #require(Guardrail.check([item], restrictions: set, scope: .family).first)
        #expect(family.outcome == .keep && family.flags.isEmpty)
    }

    @Test func theSampleIsNeverStored() throws {
        let r = try make()
        // It is built in code: no Goal, Strategy or Restriction holds its text.
        #expect(try r.store.context.fetch(FetchDescriptor<Goal>()).allSatisfy { !$0.displayText.contains("Blow bubbles") })
        #expect(try r.store.context.fetch(FetchDescriptor<Strategy>()).allSatisfy { !$0.displayText.contains("Blow bubbles") })
    }

    // MARK: Launch options

    @Test func theLabelAndLoadAreOnlyForTheDemoArgument() {
        #expect(LaunchOptions(arguments: ["app", "-demo-data"]).demoData)
        #expect(!LaunchOptions(arguments: ["app"]).demoData)
        #expect(!LaunchOptions(arguments: ["app", "-inMemoryStore", "-screen", "data"]).demoData)
        #expect(LaunchOptions(arguments: ["app", "-demo-data", "-screen", "data"]).screen == "data")
        #expect(!LaunchOptions(arguments: ["app", "demo-data"]).demoData, "the argument needs its dash")
    }

    @Test func theLabelTextComesFromTheCatalogAndPassesTheTone() {
        #expect(Copy.string("demo.label") == "Demo data")
        #expect(Tone.bannedPhrases(in: Copy.string("demo.label")).isEmpty)
        #expect(DemoLabel.identifier == "demo.label")
    }

    @Test func everyDataScreenKeyResolves() {
        let keys = ["data.title", "data.empty", "data.keep", "data.drop", "data.avoid", "data.noted", "data.scope.family",
                    "data.section.child", "data.section.careTeam", "data.section.goals", "data.section.strategies",
                    "data.section.restrictions", "data.section.guardrail"]
            + CareRole.allCases.map { "data.role.\($0.rawValue)" } + CareSetting.allCases.map { "data.setting.\($0.rawValue)" }
            + ReviewStatus.allCases.map { "data.review.\($0.rawValue)" }
        for key in keys { #expect(!Copy.string(key).hasPrefix("["), "\(key) is not in the catalog") }
    }
}
#endif
