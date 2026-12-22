import Foundation

/// The one namespace UUID for curated item IDs (spine AD-3). An item's ID is the UUIDv5 of its slug under this
/// namespace; the hashing lives in `Services/ContentLibrary.swift`. Never change this value.
nonisolated enum ContentNamespace {
    static let uuid = UUID(uuidString: "6f1d5a52-3c4e-4b8a-9d27-1a7e0c9b4f63")!
}

/// A short, memorable line that goes with an Activity.
nonisolated struct CuratedCue: Decodable, Equatable, Sendable {
    var slug: String
    var contentVersion: Int
    var text: String
}

/// A curated Activity (FR-8). Cues are nested and have their own slug.
nonisolated struct CuratedActivity: Decodable, Equatable, Sendable {
    var slug: String
    var contentVersion: Int
    var title: String
    var domain: String
    var goalDomains: [String]
    var purpose: String
    var materials: [String]
    var minutes: Int
    var steps: [String]
    var variations: [String]
    var cues: [CuratedCue]
    var coachTipSlugs: [String]
    var observe: String
    /// A short, calm supervision line, required when the materials need one (see `ContentValidator.safetyWords`).
    var safetyNote: String?

    /// What the Guardrail checks: everything a Caregiver is shown, including what to observe and the safety note.
    var guardrailText: String {
        ([title, purpose] + materials + steps + variations + cues.map(\.text) + [observe, safetyNote ?? ""]).joined(separator: "\n")
    }
}

nonisolated enum CoachTipWhen: String, Decodable, CaseIterable, Sendable {
    case afterMark, ifItGetsHard
}

/// A curated Coach Tip (FR-8).
nonisolated struct CoachTip: Decodable, Equatable, Sendable {
    var slug: String
    var contentVersion: Int
    var text: String
    var goalDomains: [String]
    var when: [CoachTipWhen]
}

/// Everything in the bundled content files.
nonisolated struct ContentBundle: Equatable, Sendable {
    var activities: [CuratedActivity]
    var coachTips: [CoachTip]
}

/// Checks a content bundle against the rules in the Story 27.5 spec. Pure: the tone check is passed in
/// (it lives outside `Domain`). Returns one message per problem, each naming the item; empty means valid.
nonisolated enum ContentValidator {
    static let minimumActivitiesPerDomain = 3
    static let minimumCoachTips = 12
    static let maximumCueLength = 80

    /// Words (a plural "s" is allowed) that must not appear in materials, steps or variations: no food as material.
    static let foodWords = ["food", "snack", "cookie", "biscuit", "cracker", "cereal", "fruit", "apple", "banana", "raisin", "grape",
                            "candy", "sweet", "chocolate", "juice", "milk", "bread", "rice", "pasta", "flour", "sugar", "honey",
                            "yoghurt", "yogurt", "cheese", "treat", "meal", "lunch", "dinner", "breakfast"]
    /// Phrases (matched from a word start, after whitespace and hyphens are normalised) that must not appear in any
    /// text: physical prompting, and medical, diagnostic or dietary advice.
    static let bannedPhrases = ["hand over hand", "physically prompt", "physical prompt", "guide their hand", "guide your child's hand",
                                "take their hand", "take your child's hand", "move their hands", "move your child's hands",
                                "hold their arm", "hold your child's arm", "diagnos", "medicat", "medicine", "dosage", "prescri",
                                "supplement", "therapy session", "your child has autism", "disorder", "symptom", "treatment",
                                "dietary", "cure"]
    /// Materials that mention one of these (a plural "s" is allowed) need a `safetyNote`.
    static let safetyWords = ["water", "bubble", "scarf", "scarve", "cloth", "small", "card"]

    private static func normalised(_ s: String) -> String {
        let dashes = "-\u{2010}\u{2011}\u{2012}\u{2013}\u{2014}\u{2015}"
        let spaced = String(s.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").map { dashes.contains($0) ? " " : $0 })
        return spaced.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    /// Whether `text` has `word` as a whole word (a plural "s" or "es" is allowed).
    static func hasWord(_ word: String, in text: String) -> Bool {
        normalised(text).range(of: #"(?<![a-z0-9])"# + NSRegularExpression.escapedPattern(for: word) + #"(?:e?s)?(?![a-z0-9])"#, options: .regularExpression) != nil
    }

    private static func hasPhrase(_ phrase: String, in text: String) -> Bool {
        normalised(text).range(of: #"(?<![a-z0-9])"# + NSRegularExpression.escapedPattern(for: phrase), options: .regularExpression) != nil
    }

    /// `tone` returns the banned phrases found in a text. `domainFamily` returns a family name for a Domain name,
    /// or nil when the Domain maps to none; it is checked only when given.
    static func problems(in content: ContentBundle, tone: (String) -> [String], domainFamily: ((String) -> String?)? = nil) -> [String] {
        var out: [String] = []
        var seen: [String: Int] = [:]
        func slug(_ s: String, _ owner: String) {
            seen[s, default: 0] += 1
            if s.range(of: #"^[a-z0-9]+(-[a-z0-9]+)*$"#, options: .regularExpression) == nil { out.append("\(owner): slug is not lowercase kebab-case") }
        }
        func text(_ s: String, _ field: String, _ owner: String) {
            if s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { out.append("\(owner): \(field) is empty"); return }
            let tones = tone(s)
            if !tones.isEmpty { out.append("\(owner): \(field) fails the tone check (\(tones.joined(separator: ", ")))") }
            for phrase in bannedPhrases where hasPhrase(phrase, in: s) { out.append("\(owner): \(field) contains \"\(phrase)\"") }
        }
        func goalDomainProblems(_ domains: [String], _ owner: String) {
            if Set(domains).count != domains.count { out.append("\(owner): duplicate goal domains") }
            guard let domainFamily else { return }
            for d in domains where domainFamily(d) == nil { out.append("\(owner): goal domain \"\(d)\" maps to no family") }
        }
        func version(_ v: Int, _ owner: String) { if v < 1 { out.append("\(owner): contentVersion must be at least 1") } }

        let tipSlugs = Set(content.coachTips.map(\.slug))
        for a in content.activities {
            let o = "activity \(a.slug)"
            slug(a.slug, o); version(a.contentVersion, o)
            text(a.title, "title", o); text(a.purpose, "purpose", o); text(a.observe, "observe", o)
            if a.domain.trimmingCharacters(in: .whitespaces).isEmpty { out.append("\(o): domain is empty") }
            else if let domainFamily, domainFamily(a.domain) == nil { out.append("\(o): domain \"\(a.domain)\" maps to no family") }
            if a.goalDomains.isEmpty { out.append("\(o): needs at least 1 goal domain") }
            goalDomainProblems(a.goalDomains, o)
            for m in a.materials { text(m, "material", o) }
            for (field, items) in [("material", a.materials), ("step", a.steps), ("variation", a.variations)] {
                for item in items { for word in foodWords where hasWord(word, in: item) { out.append("\(o): \(field) \"\(item)\" mentions food (\(word))") } }
            }
            if let note = a.safetyNote { text(note, "safetyNote", o) }
            if (a.safetyNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let word = safetyWords.first(where: { w in a.materials.contains { hasWord(w, in: $0) } }) {
                out.append("\(o): materials mention \"\(word)\", so a safetyNote is required")
            }
            if Set(a.coachTipSlugs).count != a.coachTipSlugs.count { out.append("\(o): duplicate coach tip slugs") }
            if !(2...10).contains(a.minutes) { out.append("\(o): minutes \(a.minutes) is outside 2 to 10") }
            if a.steps.count < 2 { out.append("\(o): needs at least 2 steps, has \(a.steps.count)") }
            if a.variations.isEmpty { out.append("\(o): needs at least 1 variation") }
            for (i, s) in a.steps.enumerated() { text(s, "step \(i + 1)", o) }
            for (i, v) in a.variations.enumerated() { text(v, "variation \(i + 1)", o) }
            if !(2...3).contains(a.cues.count) { out.append("\(o): needs 2 to 3 cues, has \(a.cues.count)") }
            for c in a.cues {
                let co = "cue \(c.slug)"
                slug(c.slug, co); version(c.contentVersion, co); text(c.text, "text", co)
                if c.text.count > maximumCueLength { out.append("\(co): text is longer than \(maximumCueLength) characters") }
            }
            if a.coachTipSlugs.isEmpty { out.append("\(o): needs at least 1 coach tip") }
            for t in a.coachTipSlugs where !tipSlugs.contains(t) { out.append("\(o): coach tip \"\(t)\" does not exist") }
        }
        for t in content.coachTips {
            let o = "coach tip \(t.slug)"
            slug(t.slug, o); version(t.contentVersion, o); text(t.text, "text", o)
            if t.goalDomains.isEmpty { out.append("\(o): needs at least 1 goal domain") }
            goalDomainProblems(t.goalDomains, o)
            if Set(t.when).count != t.when.count { out.append("\(o): duplicate \"when\" entries") }
            if t.when.isEmpty { out.append("\(o): needs a \"when\"") }
        }
        for (s, n) in seen.sorted(by: { $0.key < $1.key }) where n > 1 { out.append("duplicate slug \"\(s)\" (\(n) items)") }
        return out
    }

    /// Library size rules, checked on the shipped library (a planted test bundle need not meet them). `families` is
    /// every family name an Activity must cover; a family with no Activity is reported too.
    static func sizeProblems(in content: ContentBundle, families: [String], domainFamily: (String) -> String?) -> [String] {
        var out: [String] = []
        var perFamily: [String: Int] = Dictionary(uniqueKeysWithValues: families.map { ($0, 0) })
        for a in content.activities { if let f = domainFamily(a.domain) { perFamily[f, default: 0] += 1 } }
        for (family, n) in perFamily.sorted(by: { $0.key < $1.key }) where n < minimumActivitiesPerDomain {
            out.append("family \(family) has \(n) activities, needs \(minimumActivitiesPerDomain)")
        }
        if content.coachTips.count < minimumCoachTips { out.append("only \(content.coachTips.count) coach tips, needs \(minimumCoachTips)") }
        return out
    }
}
