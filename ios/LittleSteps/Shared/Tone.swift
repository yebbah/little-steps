import Foundation

/// Tone check (Story 26.3): phrases that must never appear in a catalog string. Matching is
/// case-insensitive and whole-word, after NFKC and curly-to-straight apostrophes, so "dismissed"
/// is not "Missed" and "1/100" or "2026/10" is not a score. `ToneTests` runs it over the whole catalog.
enum Tone {
    private static let word = #"(?<![\p{L}\p{N}])"#
    private static let wordEnd = #"(?![\p{L}\p{N}])"#
    private static let numberWords = "a|an|one|two|three|four|five|six|seven|eight|nine|ten|few|several"
    /// A number, `%lld` (also positional), `%@`, the plural substitution `%arg`, or a number word.
    private static let amount = #"(?:\d+|%(?:\d+\$)?(?:l?l?d|@)|%arg|"# + numberWords + ")"
    private static let unit = #"(?:(?:second|minute|hour|day|week|month)s?|(?:second|minute|hour|day|week|month)\(s\))"#

    private static func phrase(_ text: String) -> String {
        word + text.replacingOccurrences(of: " ", with: #"\s+"#) + wordEnd
    }

    /// Label and pattern for each banned phrase.
    private static let patterns: [(label: String, pattern: String)] = [
        "Missed", "Session failed", "Insufficient data", "No progress", "Network error",
        "Error 500", "Something went wrong", "Great job",
    ].map { ($0, phrase($0)) } + [
        ("/10", #"(?<![\d/])(?:\d{1,2}\s?)?/\s?10(?![\d/])"#),
        ("x out of 10", #"(?<!\d)\d{1,2}\s+(?:out\s+of|of)\s+10(?!\d)"#),
        ("streak", word + #"streaks?"# + wordEnd),
        ("failed", word + #"fail(?:s|ed|ing|ure|ures)?"# + wordEnd),
        ("score", word + #"scor(?:e|es|ed|ing)"# + wordEnd),
        ("!", #"!"#),
        ("countdown", word + amount + #"\s+"# + unit + #"\s+(?:left|remaining)"# + wordEnd),
        ("countdown", word + #"only\b[^.!?\n]{0,40}?\b(?:left|remaining)"# + wordEnd),
    ]

    /// Compiled once; the patterns are fixed, so a bad one is a programming error that fails at first use.
    private static let rules: [(label: String, regex: NSRegularExpression)] = patterns.map {
        // swiftlint:disable:next force_try
        ($0.label, try! NSRegularExpression(pattern: $0.pattern, options: [.caseInsensitive]))
    }

    /// The label of every rule (the countdown label appears twice, once per pattern).
    static var labels: [String] { rules.map(\.label) }

    /// The labels of every banned phrase found in `text` (empty when the text is fine).
    static func bannedPhrases(in text: String) -> [String] {
        let normalised = text.precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: "\u{2019}", with: "'")
        let range = NSRange(normalised.startIndex..., in: normalised)
        var labels: [String] = []
        for rule in rules where !labels.contains(rule.label) && rule.regex.firstMatch(in: normalised, range: range) != nil {
            labels.append(rule.label)
        }
        return labels
    }
}
