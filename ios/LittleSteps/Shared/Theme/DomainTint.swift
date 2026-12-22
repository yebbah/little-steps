import Foundation

extension Theme {
    /// The seven tint families, in DESIGN.md › Colors table order (the order breaks ties).
    enum DomainFamily: CaseIterable {
        case jointAttention, communication, motorImitation, play, regulation, sensory, other

        /// Keywords matched in the Domain text (DESIGN.md › Colors table).
        var keywords: [String] {
            switch self {
            case .jointAttention: ["joint attention", "social interaction", "social"]
            case .communication: ["speech", "communication", "language"]
            case .motorImitation: ["imitation", "motor", "fine motor", "gross motor", "early motor"]
            case .play: ["play"]
            case .regulation: ["regulation", "emotional"]
            case .sensory: ["sensory", "oral-motor"]
            case .other: []
            }
        }

        var tint: ColorToken {
            switch self {
            case .jointAttention: .domainJointAttention
            case .communication: .domainCommunication
            case .motorImitation: .domainMotorImitation
            case .play: .domainPlay
            case .regulation: .domainRegulation
            case .sensory: .domainSensory
            case .other: .domainOther
            }
        }

        /// An SF Symbol line drawing of an object, never a person (DESIGN.md › Shapes). It is decorative: hide it
        /// from VoiceOver (`accessibilityHidden(true)`), because the Domain label carries the meaning.
        var icon: String {
            switch self {
            case .jointAttention: "binoculars"
            case .communication: "bubble.left.and.bubble.right"
            case .motorImitation: "square.stack.3d.up"
            case .play: "soccerball"
            case .regulation: "leaf"
            case .sensory: "water.waves"
            case .other: "book"
            }
        }
    }

    /// What a Domain looks like: the family tint, its line icon, and the Domain's own text, which always
    /// travels with the tint so colour is never the only signal.
    struct DomainTint: Equatable {
        let family: DomainFamily
        let color: ColorToken
        let icon: String
        let label: String
    }

    /// Every keyword with its family, its length and its compiled pattern, in table order. Built once.
    private static let matchers: [(family: DomainFamily, length: Int, regex: NSRegularExpression)] = {
        let dashes = "-\u{2010}\u{2011}\u{2012}\u{2013}\u{2014}\u{2015}"
        return DomainFamily.allCases.flatMap { family in
            family.keywords.compactMap { keyword -> (DomainFamily, Int, NSRegularExpression)? in
                let words = keyword.split(whereSeparator: { $0 == " " || dashes.contains($0) })
                    .map { NSRegularExpression.escapedPattern(for: String($0)) }
                let pattern = #"(?<![\p{L}\p{N}])"# + words.joined(separator: "[\(dashes)\\s]+") + #"(?![\p{L}\p{N}])"#
                return (try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])).map { (family, keyword.count, $0) }
            }
        }
    }()

    /// Maps free Domain text to a family: every keyword found as whole words (case-insensitive; runs of
    /// spaces or hyphens or dashes, U+2010 to U+2015, inside a keyword match each other) competes, the
    /// longest wins, a tie goes to the family higher in the table, and no match is `other`.
    static func domainFamily(for domain: String) -> DomainFamily {
        let range = NSRange(domain.startIndex..., in: domain)
        var best: (family: DomainFamily, length: Int)?
        for matcher in matchers where matcher.regex.firstMatch(in: domain, range: range) != nil {
            if matcher.length > (best?.length ?? 0) { best = (matcher.family, matcher.length) }
        }
        return best?.family ?? .other
    }

    static func domainTint(for domain: String) -> DomainTint {
        let family = domainFamily(for: domain)
        return DomainTint(family: family, color: family.tint, icon: family.icon, label: domain)
    }
}
