import Foundation
import SwiftData
import Testing
@testable import LittleSteps

/// `ContentLibrary` (Story 27.5): reads once, returns only what passes the Guardrail against the live set.
@MainActor
struct ContentLibraryTests {
    struct Unavailable: Error {}

    static func entry(_ text: String, goals: [UUID] = []) -> RestrictionEntry {
        RestrictionEntry(id: UUID(), kind: .restriction, texts: [text], goalIDs: goals)
    }

    static func library(_ entries: [RestrictionEntry] = []) -> ContentLibrary {
        ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { RestrictionSet(version: 1, entries: entries) })
    }

    @Test func noRestrictionsReturnsEverything() throws {
        let lib = Self.library()
        let all = try ContentLibrary.load(from: Bundle(for: ContentLibrary.self))
        #expect(lib.activities(scope: .family).count == all.activities.count)
        #expect(lib.coachTips(forGoalDomains: ["Play", "Communication", "Regulation"], scope: .family).count > 0)
    }

    @Test func aFamilyRestrictionDropsMatchingActivities() throws {
        let bubbles = Self.library([Self.entry("No bubbles")])
        let plain = Self.library().activities(scope: .family)
        let kept = bubbles.activities(scope: .family)
        #expect(!kept.contains { $0.slug == "bubble-watching" })
        #expect(kept.count == plain.count - 1)
        #expect(kept.contains { $0.slug == "roll-the-ball" })
    }

    @Test func aRestrictionOnAMaterialDropsTheActivity() {
        let kept = Self.library([Self.entry("No wooden spoons")]).activities(scope: .family)
        #expect(!kept.contains { $0.slug == "tap-and-listen" })
        #expect(!kept.contains { $0.slug == "texture-basket" })
    }

    @Test func aGoalRestrictionAppliesOnlyToThatGoal() {
        let a = UUID(), b = UUID()
        let lib = Self.library([Self.entry("No bubbles", goals: [a])])
        #expect(!lib.activities(scope: .goal(a)).contains { $0.slug == "bubble-watching" })
        #expect(lib.activities(scope: .goal(b)).contains { $0.slug == "bubble-watching" })
        #expect(lib.activities(scope: .family).contains { $0.slug == "bubble-watching" })
    }

    @Test func aRestrictionDropsMatchingTips() {
        let lib = Self.library([Self.entry("No pause")])
        #expect(!lib.coachTips(forGoalDomains: ["Communication"], scope: .family).contains { $0.slug == "tip-pause-and-wait" })
    }

    @Test func activityByIDIsCheckedToo() throws {
        let id = UUIDv5.curated("bubble-watching")
        #expect(Self.library().activity(id: id, scope: .family)?.slug == "bubble-watching")
        #expect(Self.library([Self.entry("No bubbles")]).activity(id: id, scope: .family) == nil)
        #expect(Self.library().activity(id: UUID(), scope: .family) == nil)
    }

    @Test func anUnavailableSourceReturnsNothing() {
        let lib = ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { throw Unavailable() })
        #expect(lib.activities(scope: .family).isEmpty)
        #expect(lib.coachTips(forGoalDomains: ["Play", "Communication"], scope: .family).isEmpty)
        #expect(lib.activity(id: UUIDv5.curated("roll-the-ball"), scope: .family) == nil)
    }

    @Test func theSourceIsReadOnEveryReadButTheBundleIsParsedOnce() {
        var calls = 0
        let lib = ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { calls += 1; return RestrictionSet(version: 1, entries: []) })
        for _ in 0..<5 { _ = lib.activities(scope: .family) }
        #expect(lib.loadCount == 1)
        #expect(calls == 5)
    }

    @Test func aLiveRestrictionChangeShowsOnTheNextRead() {
        var entries: [RestrictionEntry] = []
        let lib = ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { RestrictionSet(version: 1, entries: entries) })
        #expect(lib.activities(scope: .family).contains { $0.slug == "bubble-watching" })
        entries = [Self.entry("No bubbles")]
        #expect(!lib.activities(scope: .family).contains { $0.slug == "bubble-watching" })
    }

    @Test func aLoadFailureGivesAnEmptyLibraryAndIsTriedOnce() {
        var tries = 0
        let lib = ContentLibrary(loader: { tries += 1; throw ContentLibrary.LoadError(file: "activities.json", underlying: "bad") },
                                 restrictions: { RestrictionSet(version: 1, entries: []) })
        #expect(lib.activities(scope: .family).isEmpty)
        #expect(lib.activities(scope: .family).isEmpty)
        #expect(tries == 1)
    }

    @Test func lookupsByGoalDomainAndWhen() {
        let lib = Self.library()
        let play = lib.activities(forGoalDomain: "play", scope: .family)
        #expect(play.count >= 3)
        #expect(play.allSatisfy { $0.goalDomains.contains("Play") || $0.domain == "Play" })
        let hard = lib.coachTips(forGoalDomains: ["Regulation"], when: .ifItGetsHard, scope: .family)
        #expect(!hard.isEmpty)
        #expect(hard.allSatisfy { $0.when.contains(.ifItGetsHard) })
        let first = lib.activities(scope: .family)[0]
        #expect(lib.cues(of: first.id, scope: .family) == first.cues)
    }

    @Test func cuesOfADroppedActivityAreNotReturned() {
        let id = UUIDv5.curated("bubble-watching")
        #expect(Self.library().cues(of: id, scope: .family).count >= 2)
        #expect(Self.library([Self.entry("No bubbles")]).cues(of: id, scope: .family).isEmpty)
    }

    @Test func coachTipsBySlugAreCheckedAndOrdered() {
        let slugs = ["tip-keep-it-short", "no-such-tip", "tip-pause-and-wait"]
        #expect(Self.library().coachTips(forSlugs: slugs, scope: .family).map(\.slug) == ["tip-keep-it-short", "tip-pause-and-wait"])
        let dropped = Self.library([Self.entry("No pause")]).coachTips(forSlugs: slugs, scope: .family)
        #expect(dropped.map(\.slug) == ["tip-keep-it-short"])
    }

    @Test func aGoalRestrictionDropsATipAndAnActivityByIDForThatGoalOnly() {
        let a = UUID(), b = UUID()
        let lib = Self.library([Self.entry("No pause", goals: [a]), Self.entry("No bubbles", goals: [a])])
        let id = UUIDv5.curated("bubble-watching")
        #expect(!lib.coachTips(forGoalDomains: ["Communication"], scope: .goal(a)).contains { $0.slug == "tip-pause-and-wait" })
        #expect(lib.coachTips(forGoalDomains: ["Communication"], scope: .goal(b)).contains { $0.slug == "tip-pause-and-wait" })
        #expect(lib.activity(id: id, scope: .goal(a)) == nil)
        #expect(lib.activity(id: id, scope: .goal(b)) != nil)
    }

    @Test func everyTextPartOfAnActivityIsChecked() {
        let planted = ContentValidationTests.activity("planted") {
            $0.purpose = "Zebra purpose."; $0.variations = ["Giraffe variation."]; $0.cues[0].text = "Lion cue."
            $0.observe = "Does an otter appear?"; $0.safetyNote = "Stay with the walrus."
        }
        let content = ContentBundle(activities: [planted], coachTips: [ContentValidationTests.tip()])
        func kept(_ restriction: String?) -> Bool {
            let entries = restriction.map { [Self.entry($0)] } ?? []
            let lib = ContentLibrary(loader: { content }, restrictions: { RestrictionSet(version: 1, entries: entries) })
            return !lib.activities(scope: .family).isEmpty
        }
        #expect(kept(nil))
        for word in ["No zebra", "No giraffe", "No lion", "No otter", "No walrus", "No ball", "No roll"] {
            #expect(!kept(word), Comment(rawValue: word))
        }
    }

    @Test func goalDomainLookupReturnsOnlyTipsListingThatDomain() {
        let tips = Self.library().coachTips(forGoalDomains: ["Sensory"], scope: .family)
        #expect(!tips.isEmpty)
        #expect(tips.allSatisfy { $0.goalDomains.contains("Sensory") })
        #expect(!tips.contains { $0.slug == "tip-calm-body-first" })
    }

    @Test func loadFailedIsTrueAfterAFailedLoadOnly() {
        let bad = ContentLibrary(loader: { throw ContentLibrary.LoadError(file: "activities.json", underlying: "bad") },
                                 restrictions: { RestrictionSet(version: 1, entries: []) })
        #expect(!bad.loadFailed)
        _ = bad.activities(scope: .family)
        #expect(bad.loadFailed)
        let good = Self.library()
        _ = good.activities(scope: .family)
        #expect(!good.loadFailed)
    }

    @Test func aRestrictionSavedThroughGoalStoreDropsAnActivity() throws {
        let (store, _, _) = StoreContextTests.makeStore()
        try StoreContextTests.seedCaregiver(store)
        let goals = GoalStore(store)
        let lib = ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { try goals.restrictionSet() })
        #expect(lib.activities(scope: .family).contains { $0.slug == "bubble-watching" })
        let team = CareTeamStore(store)
        let member = try team.addMember(CareTeamMemberDraft(role: .slp))
        _ = try goals.createRestriction(RestrictionDraft(text: "No bubbles", source: .careTeamMember(member.id)))
        #expect(!lib.activities(scope: .family).contains { $0.slug == "bubble-watching" })
    }

    @Test func idsAndNamespaceArePinned() {
        #expect(ContentNamespace.uuid == UUID(uuidString: "6F1D5A52-3C4E-4B8A-9D27-1A7E0C9B4F63"))
        #expect(UUIDv5.curated("roll-the-ball") == UUID(uuidString: "F5EE11D0-B3C1-5DBE-8F97-888656F8573B"))
        #expect(UUIDv5.curated("bubble-watching") == UUID(uuidString: "41BA183A-385B-5F74-A9E9-31C8B173570F"))
    }

    @Test func readingNeverWritesToTheStore() throws {
        let (store, container, _) = StoreContextTests.makeStore()
        try StoreContextTests.seedCaregiver(store)
        let goals = GoalStore(store)
        let lib = ContentLibrary(bundle: Bundle(for: ContentLibrary.self), restrictions: { try goals.restrictionSet() })
        let before = try container.mainContext.fetchCount(FetchDescriptor<Strategy>())
        for _ in 0..<3 { _ = lib.activities(scope: .family); _ = lib.coachTips(forGoalDomains: ["Play"], scope: .family) }
        #expect(!container.mainContext.hasChanges)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Strategy>()) == before)
        #expect(!lib.activities(scope: .family).isEmpty)
    }
}
