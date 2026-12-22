import Foundation

/// What is being checked (spine AD-10).
nonisolated enum GuardrailItemKind: String, Codable, CaseIterable, Sendable {
    case activity, planItem, prepCard, coachTip
}

/// One thing the app is about to show. `origin` decides what happens on a match.
nonisolated struct GuardrailItem: Equatable, Sendable {
    var id: UUID = UUID()
    var kind: GuardrailItemKind
    var origin: GoalOrigin
    var text: String
}

/// Where the item will be shown: for the Family, or for one Goal.
nonisolated enum GuardrailScope: Equatable, Sendable {
    case family
    case goal(UUID)
}

nonisolated enum RestrictionEntryKind: String, Codable, Sendable {
    case restriction, sensitivity
}

/// A Restriction or an "avoid" sensitivity as the Guardrail sees it. No Goal IDs means Family-level;
/// every sensitivity is Family-level.
nonisolated struct RestrictionEntry: Equatable, Sendable {
    var id: UUID
    var kind: RestrictionEntryKind
    /// The original text and the Caregiver's wording (a sensitivity has its text only).
    var texts: [String]
    var avoidTerms: [String] = []
    var goalIDs: [UUID] = []
}

/// The live Restriction set. `version` is `Family.restrictionSetVersion` when it was read.
nonisolated struct RestrictionSet: Equatable, Sendable {
    var version: Int
    var entries: [RestrictionEntry]
}

nonisolated enum GuardrailOutcome: String, Codable, Sendable {
    case keep, drop
}

nonisolated enum GuardrailFlag: String, Codable, Sendable {
    /// A prescribed item matched a Restriction.
    case restrictionConflict
    /// A prescribed item could not be checked.
    case checkUnavailable
}

nonisolated struct GuardrailDecision: Equatable, Sendable {
    var itemID: UUID
    var outcome: GuardrailOutcome
    var flags: [GuardrailFlag] = []
    /// The Restrictions and sensitivities the item matched.
    var matchedEntryIDs: [UUID] = []
}

/// The decisions for one check, and the version they were computed for. Valid only for that version.
nonisolated struct GuardrailResult: Equatable, Sendable {
    var version: Int
    var decisions: [GuardrailDecision]

    func isValid(for set: RestrictionSet) -> Bool { isValid(for: set.version) }
    func isValid(for version: Int) -> Bool { self.version == version }

    /// The version of a result computed with the lookup unavailable: no real set has it, so it is never valid.
    static let unavailableVersion = -1
}

/// The one check every shown item passes (spine AD-10). Pure: a deterministic match against the entries in
/// scope first, then the scope step, which fails closed for AI items until Epic 13 supplies a classifier.
/// A `nil` set means the lookup was unavailable.
nonisolated enum Guardrail {
    static func check(_ items: [GuardrailItem], restrictions: RestrictionSet?, scope: GuardrailScope) -> [GuardrailDecision] {
        guard let restrictions else { return items.map(uncheckable) }
        let inScope = restrictions.entries.filter { applies($0, to: scope) }
        let compiled = inScope.map { (entry: $0, phrases: phrases(of: $0)) }
        return items.map { item in
            let words = PhraseMatcher.words(item.text)
            let matched = compiled.filter { rule in rule.phrases.contains { PhraseMatcher.contains(words, $0) } }.map(\.entry.id)
            if !matched.isEmpty {
                return item.origin == .prescribed
                    ? GuardrailDecision(itemID: item.id, outcome: .keep, flags: [.restrictionConflict], matchedEntryIDs: matched)
                    : GuardrailDecision(itemID: item.id, outcome: .drop, matchedEntryIDs: matched)
            }
            // Scope step: no classifier exists yet, so an AI item cannot be cleared and is dropped.
            if item.origin == .aiSuggested { return GuardrailDecision(itemID: item.id, outcome: .drop) }
            return GuardrailDecision(itemID: item.id, outcome: .keep)
        }
    }

    /// `check`, with the decisions tied to the set's version. A `nil` set gives a result that is never valid.
    static func result(items: [GuardrailItem], restrictions: RestrictionSet?, scope: GuardrailScope) -> GuardrailResult {
        GuardrailResult(version: restrictions?.version ?? GuardrailResult.unavailableVersion,
                        decisions: check(items, restrictions: restrictions, scope: scope))
    }

    /// The check could not run: a prescribed item is kept and flagged, anything else is dropped.
    private static func uncheckable(_ item: GuardrailItem) -> GuardrailDecision {
        item.origin == .prescribed
            ? GuardrailDecision(itemID: item.id, outcome: .keep, flags: [.checkUnavailable])
            : GuardrailDecision(itemID: item.id, outcome: .drop)
    }

    private static func applies(_ entry: RestrictionEntry, to scope: GuardrailScope) -> Bool {
        if entry.goalIDs.isEmpty { return true }
        if case .goal(let id) = scope { return entry.goalIDs.contains(id) }
        return false
    }

    private static func phrases(of entry: RestrictionEntry) -> [[String]] {
        var out: [[String]] = []
        for text in entry.texts { out += PhraseMatcher.targets(text, sensitivity: entry.kind == .sensitivity) }
        for term in entry.avoidTerms { out.append(PhraseMatcher.words(term)) }
        return out
    }
}
