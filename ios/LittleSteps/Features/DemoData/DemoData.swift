#if DEBUG
import Foundation

/// The Debug-only demo Family (Story 27.6, opened with `-demo-data`). Everything here is invented and generic.
/// `load` writes only through the Stores, so what the data screen shows is what real screens will get. It runs
/// against an in-memory container and a throwaway `UserDefaults` suite, never the on-disk store.
enum DemoData {
    /// The sample therapist-prescribed item for the Guardrail section. Built here and never stored. Under the
    /// Joint attention Goal it matches the "No bubbles" Restriction, so it is kept with `restrictionConflict`.
    static let prescribedSample = GuardrailItem(
        id: UUID(uuidString: "0d3a7c5e-8b1f-4e62-a9d4-5c2f6b7e1a30")!,
        kind: .planItem, origin: .prescribed, text: "Blow bubbles together")

    /// The Domain of the Goal the sample item and the "No bubbles" Restriction belong to.
    static let jointAttention = "Joint attention"

    /// A fresh suite for `StoreContext`, so the real `localCaregiverID` is never read or written.
    static func makeDefaults() -> UserDefaults {
        let name = "app.littlesteps.demo.\(UUID().uuidString)"
        // Never fall back to the standard defaults: that would let demo mode touch the real `localCaregiverID`.
        guard let suite = UserDefaults(suiteName: name) else { preconditionFailure("The demo defaults suite could not be made") }
        suite.removePersistentDomain(forName: name)
        return suite
    }

    /// The container and defaults choice for a launch (used by `LittleStepsApp.init`): demo mode is in memory with a
    /// throwaway suite; otherwise the store follows `-inMemoryStore` and the defaults are the standard ones.
    static func environment(for options: LaunchOptions) -> (inMemory: Bool, defaults: UserDefaults) {
        options.demoData ? (true, makeDefaults()) : (options.inMemoryStore, .standard)
    }

    /// What `load` made, for tests.
    struct Loaded {
        var therapist: CareTeamMember
        var teacher: CareTeamMember
        var period: GoalPeriod
        var communicationGoal: Goal
        var jointAttentionGoal: Goal
        var proposedGoal: Goal
    }

    /// Fills the Family, Child Profile, Care Team, Goals, Strategies and Restrictions through the Stores.
    /// `today` is the first day of the Goal Period (it runs 90 days).
    @discardableResult
    static func load(family: FamilyStore, child: ChildStore, careTeam: CareTeamStore, goals: GoalStore,
                     today: LocalDate? = nil) throws -> Loaded {
        try family.createFamily(displayName: "Demo caregiver", consentVersion: "1")
        guard let caregiver = family.currentCaregiver else { throw StoreError.noCaregiver }

        try child.saveChildProfile(ChildProfileDraft(
            nickname: "Sunny", ageBand: "5 to 6 years",
            interests: ["Trains", "Songs", "Picture books"],
            materials: ["Soft blocks", "Scarves", "Cardboard boxes"],
            engagementNotes: "Joins in best in short, calm sessions with a favourite toy nearby.",
            sensitivities: [
                SensitivityDraft(text: "Loud sudden noises", avoid: true),
                SensitivityDraft(text: "Prefers soft lighting", avoid: false),
            ]))

        let therapist = try careTeam.addMember(CareTeamMemberDraft(
            role: .slp, discipline: "Speech and language", careSetting: .clinic, displayLabel: "Therapist"))
        try replaceTerms(of: therapist, with: ["Not started", "Emerging", "Practising", "Achieved"], in: careTeam)
        let levels = careTeam.promptLevelChoices()
        // By position, so a renamed default does not stop the load: Model is the third default level, Verbal the fifth.
        guard let model = levels.first(where: { $0.ordinal == 2 }),
              let verbal = levels.first(where: { $0.ordinal == 4 }) else { throw StoreError.invalid("promptLevel") }
        try careTeam.setMapping(member: therapist, level: model, label: "Show them first")
        try careTeam.setMapping(member: therapist, level: verbal, label: "Word or hint")

        let teacher = try careTeam.addMember(CareTeamMemberDraft(
            role: .earlyInterventionTeacher, discipline: "Early years", careSetting: .school, displayLabel: "Teacher"))
        try replaceTerms(of: teacher, with: ["Introduced", "With support", "On their own", "Mastered"], in: careTeam)

        let start = today ?? FamilyCalendar().day(of: Date(), timeZoneID: TimeZone.current.identifier)
        let period = try goals.startFirstPeriod(for: therapist, start: start, end: start.adding(days: 90), label: "Demo period")
        let source = GoalSource.careTeamMember(therapist.id)
        let communication = try goals.createGoal(GoalDraft(
            domain: "Communication", text: "Asks for a favourite item using a word or a sign", source: source, type: .structured,
            criterion: GoalCriterion(kind: .trials, target: 4, outOf: 5, promptLevelID: verbal.id)))
        let attention = try goals.createGoal(GoalDraft(
            domain: jointAttention, text: "Shares attention with a caregiver during a picture book", source: source, type: .narrative))
        let proposed = try goals.createGoal(GoalDraft(
            domain: "Motor and imitation", text: "Copies simple actions during songs", source: .caregiver(caregiver.id),
            type: .narrative, proposedTo: therapist.id))

        try goals.createStrategy(StrategyDraft(text: "Wait a few seconds before offering a prompt", source: source, goalIDs: [communication.id]))
        try goals.createStrategy(StrategyDraft(text: "Sit face to face, at eye level", source: source, goalIDs: [attention.id]))

        try goals.createRestriction(RestrictionDraft(text: "No hand-over-hand prompting", source: source, avoidTerms: ["hand over hand"]))
        try goals.createRestriction(RestrictionDraft(text: "No bubbles", source: source, goalIDs: [attention.id]))

        return Loaded(therapist: therapist, teacher: teacher, period: period, communicationGoal: communication,
                      jointAttentionGoal: attention, proposedGoal: proposed)
    }

    /// A new member copies the Family default terms; the demo members use their own, so the copies are retired.
    private static func replaceTerms(of member: CareTeamMember, with labels: [String], in careTeam: CareTeamStore) throws {
        for term in careTeam.terms(for: member, includeRetired: false) { try careTeam.retireTerm(term) }
        for label in labels { try careTeam.addTerm(label: label, member: member) }
    }
}
#endif
