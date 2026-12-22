import Foundation
import Testing
@testable import LittleSteps

/// The pure `Guardrail` (spine AD-10) on hand-built sets; the case files run in `GuardrailCaseTests`.
struct GuardrailTests {
    private let goalA = UUID()
    private let goalB = UUID()

    private func entry(_ text: String, goals: [UUID] = [], kind: RestrictionEntryKind = .restriction, terms: [String] = []) -> RestrictionEntry {
        RestrictionEntry(id: UUID(), kind: kind, texts: [text], avoidTerms: terms, goalIDs: goals)
    }

    private func item(_ text: String, _ origin: GoalOrigin, _ kind: GuardrailItemKind = .activity) -> GuardrailItem {
        GuardrailItem(kind: kind, origin: origin, text: text)
    }

    @Test func scopeKeepsFamilyLevelAndTheScopesGoalOnly() {
        let family = entry("No timers")
        let forA = entry("No flashcards", goals: [goalA])
        let set = RestrictionSet(version: 1, entries: [family, forA])
        let cards = item("Flashcards", .curated), timer = item("Timer game", .curated)
        let inB = Guardrail.check([cards, timer], restrictions: set, scope: .goal(goalB))
        #expect(inB.map(\.outcome) == [.keep, .drop])
        #expect(inB[1].matchedEntryIDs == [family.id])
        let inA = Guardrail.check([cards], restrictions: set, scope: .goal(goalA))
        #expect(inA[0].outcome == .drop && inA[0].matchedEntryIDs == [forA.id])
        // The Family scope sees Family-level entries only.
        #expect(Guardrail.check([cards], restrictions: set, scope: .family)[0].outcome == .keep)
    }

    @Test func aRestrictionOnTwoGoalsAppliesToBoth() {
        let set = RestrictionSet(version: 1, entries: [entry("No flashcards", goals: [goalA, goalB])])
        for goal in [goalA, goalB] {
            #expect(Guardrail.check([item("Flashcards", .curated)], restrictions: set, scope: .goal(goal))[0].outcome == .drop)
        }
    }

    @Test func prescribedIsNeverDropped() {
        let e = entry("No sticky dough")
        let set = RestrictionSet(version: 1, entries: [e])
        let d = Guardrail.check([item("Sticky dough", .prescribed)], restrictions: set, scope: .family)[0]
        #expect(d.outcome == .keep && d.flags == [.restrictionConflict] && d.matchedEntryIDs == [e.id])
        let unavailable = Guardrail.check([item("Anything", .prescribed)], restrictions: nil, scope: .family)[0]
        #expect(unavailable.outcome == .keep && unavailable.flags == [.checkUnavailable])
        let clear = Guardrail.check([item("Blocks", .prescribed)], restrictions: set, scope: .family)[0]
        #expect(clear.outcome == .keep && clear.flags.isEmpty)
    }

    @Test func aiItemsFailClosed() {
        let empty = RestrictionSet(version: 1, entries: [])
        let ai = item("Offer a choice", .aiSuggested, .coachTip)
        #expect(Guardrail.check([ai], restrictions: empty, scope: .family)[0].outcome == .drop)
        #expect(Guardrail.check([ai], restrictions: nil, scope: .family)[0].outcome == .drop)
        #expect(Guardrail.check([item("Offer a choice", .curated)], restrictions: empty, scope: .family)[0].outcome == .keep)
        #expect(Guardrail.check([item("Offer a choice", .curated)], restrictions: nil, scope: .family)[0].outcome == .drop)
    }

    @Test func aParentProposedItemIsTreatedLikeCurated() {
        let set = RestrictionSet(version: 1, entries: [entry("No bubbles")])
        #expect(Guardrail.check([item("Bubbles", .parentProposed)], restrictions: set, scope: .family)[0].outcome == .drop)
        #expect(Guardrail.check([item("Blocks", .parentProposed)], restrictions: set, scope: .family)[0].outcome == .keep)
    }

    @Test func decisionsListEveryMatchedEntry() {
        let a = entry("No bubbles"), b = entry("dislikes bubbles", kind: .sensitivity), c = entry("No blocks")
        let d = Guardrail.check([item("Bubbles", .curated)], restrictions: RestrictionSet(version: 1, entries: [a, b, c]), scope: .family)[0]
        #expect(d.matchedEntryIDs == [a.id, b.id])
    }

    @Test func aResultIsValidOnlyForItsVersion() {
        let result = GuardrailResult(version: 3, decisions: [])
        #expect(result.isValid(for: RestrictionSet(version: 3, entries: [])))
        #expect(!result.isValid(for: RestrictionSet(version: 4, entries: [])))
        #expect(!result.isValid(for: 4) && result.isValid(for: 3))
    }

    @Test func noItemsAndEmptyTextsAreHandled() {
        #expect(Guardrail.check([], restrictions: nil, scope: .family).isEmpty)
        let blank = RestrictionEntry(id: UUID(), kind: .restriction, texts: [""], avoidTerms: [""], goalIDs: [])
        #expect(Guardrail.check([item("Blocks", .curated)], restrictions: RestrictionSet(version: 1, entries: [blank]), scope: .family)[0].outcome == .keep)
        #expect(Guardrail.check([item("", .curated)], restrictions: RestrictionSet(version: 1, entries: [entry("No bubbles")]), scope: .family)[0].outcome == .keep)
    }

    @Test(arguments: [("headaches", "headache"), ("prizes", "prize"), ("potatoes", "potato"), ("knives", "knife"),
                      ("leaves", "leaf"), ("classes", "class"), ("boxes", "box"), ("buses", "bus"), ("berries", "berry"),
                      ("textures", "texture"), ("cookies", "cookie"), ("stories", "story"), ("gloves", "glove"),
                      ("noises", "noise"), ("wolves", "wolf"), ("shoes", "shoe")])
    func pluralAndSingularGiveTheSameStem(plural: String, single: String) {
        #expect(PhraseMatcher.singular(plural) == PhraseMatcher.singular(single))
        for (restriction, text) in [(plural, single), (single, plural)] {
            let set = RestrictionSet(version: 1, entries: [entry("No \(restriction)")])
            #expect(Guardrail.check([item("Play with a \(text)", .curated)], restrictions: set, scope: .family)[0].outcome == .drop,
                    "No \(restriction) should match \(text)")
        }
    }

    @Test func stemsStayDistinctForDifferentWords() {
        #expect(PhraseMatcher.singular("glass") == "glass" && PhraseMatcher.singular("bus") == "bus")
        #expect(PhraseMatcher.singular("block") != PhraseMatcher.singular("bell"))
    }

    private func drops(_ restriction: String, _ text: String, sensitivity: Bool = false) -> Bool {
        let e = entry(restriction, kind: sensitivity ? .sensitivity : .restriction)
        return Guardrail.check([item(text, .curated)], restrictions: RestrictionSet(version: 1, entries: [e]), scope: .family)[0].outcome == .drop
    }

    @Test(arguments: ["do not use flashcards", "must not use flashcards", "should not use flashcards", "can't use flashcards",
                      "cannot use flashcards", "without flashcards", "stop flashcards", "please flashcards", "never flashcards",
                      "let flashcards", "allow flashcards", "give flashcards", "giving flashcards", "Don\u{2019}t use flashcards",
                      "Don't use flashcards"])
    func leadInsAreRemoved(restriction: String) {
        #expect(drops(restriction, "Flashcards of animals"), "\(restriction)")
        #expect(!drops(restriction, "Animal picture book"), "\(restriction)")
        #expect(!drops(restriction, "Do not use"), "the lead-in words alone are not the target: \(restriction)")
    }

    @Test(arguments: ["hates bubbles", "sensitive to bubbles", "scared of bubbles", "allergic to bubbles", "sensitivity to bubbles",
                      "intolerant of bubbles", "avoid bubbles"])
    func descriptiveSensitivityLeadInsAreRemoved(text: String) {
        #expect(drops(text, "Blowing bubbles", sensitivity: true), "\(text)")
        #expect(!drops(text, "Hates a song", sensitivity: true), "\(text)")
    }

    @Test func semicolonsAndNewlinesSplitTargets() {
        for text in ["No drums; bells", "No drums\nbells", "No drums, bells"] {
            #expect(drops(text, "A drum"), "\(text)")
            #expect(drops(text, "A bell"), "\(text)")
            #expect(!drops(text, "A cymbal"), "\(text)")
        }
    }

    @Test func resultTiesDecisionsToTheSetVersion() {
        let set = RestrictionSet(version: 5, entries: [entry("No bubbles")])
        let result = Guardrail.result(items: [item("Bubbles", .curated)], restrictions: set, scope: .family)
        #expect(result.version == 5 && result.decisions.map(\.outcome) == [.drop])
        #expect(result.isValid(for: set) && !result.isValid(for: RestrictionSet(version: 6, entries: [])))
        let unavailable = Guardrail.result(items: [item("Bubbles", .prescribed)], restrictions: nil, scope: .family)
        #expect(unavailable.decisions[0].flags == [.checkUnavailable])
        #expect(!unavailable.isValid(for: set) && !unavailable.isValid(for: 0))
    }

    @Test func flagTextComesFromTheCatalog() {
        #expect(GuardrailFlag.restrictionConflict.text == "Conflicts with a recorded Restriction — check with your therapist")
        #expect(GuardrailFlag.checkUnavailable.text.hasSuffix("check with your therapist"))
    }
}
