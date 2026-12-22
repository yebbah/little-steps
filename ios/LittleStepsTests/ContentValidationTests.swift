import Foundation
import Testing
@testable import LittleSteps

/// The curated content rules (Story 27.5): the shipped library is valid, and planted faults are caught.
@MainActor
struct ContentValidationTests {
    static func family(_ domain: String) -> String? {
        let f = Theme.domainFamily(for: domain)
        return f == .other ? nil : String(describing: f)
    }

    static let families = Theme.DomainFamily.allCases.filter { $0 != .other }.map { String(describing: $0) }

    static func problems(_ content: ContentBundle) -> [String] {
        ContentValidator.problems(in: content, tone: Tone.bannedPhrases(in:), domainFamily: family)
    }

    static func shipped() throws -> ContentBundle { try ContentLibrary.load(from: Bundle(for: ContentLibrary.self)) }

    static func cue(_ slug: String, _ text: String = "Wait and watch.") -> CuratedCue { CuratedCue(slug: slug, contentVersion: 1, text: text) }

    static func tip(_ slug: String = "tip-a", text: String = "Wait a moment.") -> CoachTip {
        CoachTip(slug: slug, contentVersion: 1, text: text, goalDomains: ["Play"], when: [.afterMark])
    }

    static func activity(_ slug: String = "act-a", mutate: (inout CuratedActivity) -> Void = { _ in }) -> CuratedActivity {
        var a = CuratedActivity(slug: slug, contentVersion: 1, title: "Roll the ball", domain: "Play", goalDomains: ["Play"],
                                purpose: "Take turns.", materials: ["a soft ball"], minutes: 5, steps: ["Roll it.", "Wait."],
                                variations: ["Sit closer."], cues: [cue("\(slug)-c1"), cue("\(slug)-c2")],
                                coachTipSlugs: ["tip-a"], observe: "Does your child roll it back?")
        mutate(&a)
        return a
    }

    static func bundle(_ a: CuratedActivity = activity()) -> ContentBundle { ContentBundle(activities: [a], coachTips: [tip()]) }

    // MARK: The shipped library

    @Test func theShippedLibraryDecodesAndValidates() throws {
        let content = try Self.shipped()
        let found = Self.problems(content); #expect(found.isEmpty, Comment(rawValue: "\(found)"))
        #expect(ContentValidator.sizeProblems(in: content, families: Self.families, domainFamily: Self.family).isEmpty)
    }

    @Test func theShippedLibraryHasEnoughOfEverything() throws {
        let content = try Self.shipped()
        let families = Dictionary(grouping: content.activities) { Theme.domainFamily(for: $0.domain) }
        for family in Theme.DomainFamily.allCases where family != .other {
            #expect((families[family]?.count ?? 0) >= 3, "family \(family)")
        }
        #expect(families[.other] == nil)
        #expect(content.activities.count >= 18)
        #expect(content.coachTips.count >= 12)
    }

    @Test func idsAreUUIDv5OfTheSlug() throws {
        let content = try Self.shipped()
        let dns = UUID(uuidString: "6ba7b810-9dad-11d1-80b4-00c04fd430c8")!
        #expect(UUIDv5.make(namespace: dns, name: "www.example.com") == UUID(uuidString: "2ed6657d-e927-568b-95e1-2665a8aea6a2"))
        let a = try #require(content.activities.first)
        #expect(a.id == UUIDv5.make(namespace: ContentNamespace.uuid, name: a.slug))
        let ids = content.activities.map(\.id) + content.activities.flatMap(\.cues).map(\.id) + content.coachTips.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func aMissingFileNamesTheFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("c5-empty-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let empty = try #require(Bundle(url: dir))
        do { _ = try ContentLibrary.load(from: empty); Issue.record("expected a failure") }
        catch let error as ContentLibrary.LoadError { #expect(error.file == "activities.json") }
    }

    @Test func aBrokenFileNamesTheFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("c5-broken-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try Data("{\"activities\": [{}]}".utf8).write(to: dir.appendingPathComponent("activities.json"))
        let broken = try #require(Bundle(url: dir))
        do { _ = try ContentLibrary.load(from: broken); Issue.record("expected a failure") }
        catch let error as ContentLibrary.LoadError { #expect(error.file == "activities.json") }
    }

    // MARK: Planted faults

    @Test func aValidPlantedBundlePasses() { #expect(Self.problems(Self.bundle()).isEmpty) }

    @Test func duplicateSlugsAreReported() {
        var content = Self.bundle()
        content.coachTips.append(Self.tip("act-a"))
        #expect(Self.problems(content).contains { $0.contains("duplicate slug \"act-a\"") })
        var cueClash = Self.bundle()
        cueClash.activities[0].cues[1].slug = "tip-a"
        #expect(Self.problems(cueClash).contains { $0.contains("duplicate slug \"tip-a\"") })
    }

    @Test func badSlugFormatIsReported() {
        #expect(Self.problems(Self.bundle(Self.activity("Bad_Slug"))).contains { $0.contains("kebab-case") })
    }

    @Test func missingFieldsAndBoundsAreReported() {
        func has(_ mutate: (inout CuratedActivity) -> Void, _ part: String) {
            let found = Self.problems(Self.bundle(Self.activity(mutate: mutate)))
            #expect(found.contains { $0.contains(part) }, "expected \(part) in \(found)")
        }
        has({ $0.cues = [Self.cue("c1")] }, "2 to 3 cues")
        has({ $0.cues += [Self.cue("c3"), Self.cue("c4")] }, "2 to 3 cues")
        has({ $0.steps = [] }, "at least 2 steps")
        has({ $0.minutes = 15 }, "minutes 15")
        has({ $0.minutes = 1 }, "minutes 1")
        has({ $0.coachTipSlugs = ["no-such-tip"] }, "does not exist")
        has({ $0.coachTipSlugs = [] }, "at least 1 coach tip")
        has({ $0.variations = [] }, "variation")
        has({ $0.goalDomains = [] }, "goal domain")
        has({ $0.contentVersion = 0 }, "contentVersion")
        has({ $0.title = "  " }, "title is empty")
        has({ $0.domain = "Something else" }, "maps to no family")
        has({ $0.cues[0].text = String(repeating: "word ", count: 30) }, "longer than")
    }

    @Test func aTipNeedsDomainsAndAWhen() {
        var content = Self.bundle()
        content.coachTips[0].goalDomains = []
        content.coachTips[0].when = []
        let found = Self.problems(content)
        #expect(found.contains { $0.contains("goal domain") })
        #expect(found.contains { $0.contains("\"when\"") })
    }

    @Test func toneFailuresAreReportedInEveryTextField() {
        #expect(Self.problems(Self.bundle(Self.activity { $0.purpose = "Great job!" })).contains { $0.contains("tone") })
        #expect(Self.problems(Self.bundle(Self.activity { $0.cues[0].text = "Keep the streak." })).contains { $0.contains("tone") })
        var content = Self.bundle()
        content.coachTips[0].text = "You failed."
        #expect(Self.problems(content).contains { $0.contains("tone") })
    }

    @Test func foodPhysicalPromptingAndMedicalAdviceAreReported() {
        #expect(Self.problems(Self.bundle(Self.activity { $0.materials = ["a plate of crackers"] })).contains { $0.contains("mentions food") })
        #expect(Self.problems(Self.bundle(Self.activity { $0.steps = ["Use hand-over-hand help.", "Wait."] })).contains { $0.contains("hand over hand") })
        #expect(Self.problems(Self.bundle(Self.activity { $0.purpose = "This can help a diagnosis." })).contains { $0.contains("diagnos") })
    }

    @Test func sizeRulesAreReported() {
        let found = ContentValidator.sizeProblems(in: Self.bundle(), families: Self.families, domainFamily: Self.family)
        #expect(found.contains { $0.contains("needs 3") })
        #expect(found.contains { $0.contains("coach tips") })
    }

    @Test func sizeRulesCoverEveryFamilyEvenWithNoActivity() {
        let found = ContentValidator.sizeProblems(in: Self.bundle(), families: Self.families, domainFamily: Self.family)
        #expect(found.contains { $0.contains("family sensory has 0") })
    }

    @Test func safetyNoteIsRequiredForRiskyMaterials() {
        for material in ["a bowl of water", "bubble solution", "a light scarf", "a soft cloth", "a small blanket", "playing cards", "two Cards"] {
            let found = Self.problems(Self.bundle(Self.activity { $0.materials = [material] }))
            #expect(found.contains { $0.contains("safetyNote is required") }, "\(material)")
            let withNote = Self.problems(Self.bundle(Self.activity { $0.materials = [material]; $0.safetyNote = "Stay beside your child." }))
            #expect(withNote.isEmpty, "\(withNote)")
        }
        #expect(Self.problems(Self.bundle(Self.activity { $0.materials = ["a cardboard box"] })).isEmpty)
        #expect(Self.problems(Self.bundle(Self.activity { $0.materials = ["water"]; $0.safetyNote = " " })).contains { $0.contains("safetyNote") })
    }

    @Test func safetyNoteIsToneChecked() {
        #expect(Self.problems(Self.bundle(Self.activity { $0.safetyNote = "Be careful!" })).contains { $0.contains("tone") })
    }

    @Test func goalDomainsMustMapAndNotRepeat() {
        #expect(Self.problems(Self.bundle(Self.activity { $0.goalDomains = ["Nonsense"] })).contains { $0.contains("goal domain \"Nonsense\"") })
        #expect(Self.problems(Self.bundle(Self.activity { $0.goalDomains = ["Play", "Play"] })).contains { $0.contains("duplicate goal domains") })
        var content = Self.bundle()
        content.coachTips[0].goalDomains = ["Nonsense"]
        #expect(Self.problems(content).contains { $0.contains("maps to no family") })
        #expect(Self.problems(Self.bundle(Self.activity { $0.coachTipSlugs = ["tip-a", "tip-a"] })).contains { $0.contains("duplicate coach tip") })
    }

    @Test func foodIsMatchedAsWholeWordsInMaterialsStepsAndVariations() {
        func food(_ mutate: (inout CuratedActivity) -> Void) -> Bool {
            Self.problems(Self.bundle(Self.activity(mutate: mutate))).contains { $0.contains("mentions food") }
        }
        #expect(food { $0.materials = ["a few Crackers"] })
        #expect(food { $0.steps = ["Roll it.", "Share a snack."] })
        #expect(food { $0.variations = ["Use some raisins."] })
        #expect(!food { $0.materials = ["a price tag"] })
        #expect(!food { $0.steps = ["Roll it.", "Ask about the treatment of the toy."] })
    }

    @Test func bannedPhrasesIgnoreWhitespaceAndHyphenVariants() {
        func banned(_ step: String) -> Bool {
            Self.problems(Self.bundle(Self.activity { $0.steps = [step, "Wait."] })).contains { $0.contains("contains") }
        }
        for step in ["Use hand over hand.", "Use hand-over-hand help.", "Use  Hand\u{2011}Over\u{2011}Hand help.", "Take their hand.", "Take your child\u{2019}s hand.",
                     "Move their hands.", "Move your child's hands.", "Hold their arm.", "Hold your child's arm.", "This will cure it."] {
            #expect(banned(step), Comment(rawValue: step))
        }
        #expect(!banned("Keep it secure and calm."))
    }

    @Test func theShippedActivitiesWithRiskyMaterialsHaveASafetyNote() throws {
        let content = try Self.shipped()
        #expect(content.activities.contains { $0.safetyNote != nil })
        #expect(content.activities.first { $0.slug == "pour-and-splash" }?.safetyNote != nil)
    }
}
