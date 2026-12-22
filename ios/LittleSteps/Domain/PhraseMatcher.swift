import Foundation

/// The deterministic text matching of the Guardrail (spine AD-10), ported from the web version.
/// Text is lowercased, punctuation becomes a space and a plural ending is ignored; a phrase matches when
/// its words appear in a row, whole words only. A Restriction reads "no X" or "don't use X, Y" while a
/// conflicting item says "X", so a Restriction is reduced to target phrases: leading avoid words, then
/// lead-in verbs are removed and what is left is split on "or", "and", "and/or" and commas. A sensitivity
/// first loses its descriptive lead-in.
nonisolated enum PhraseMatcher {
    /// Avoid words after normalising ("don't" loses its apostrophe).
    private static let avoidWords: Set<String> = canon(["no", "not", "never", "avoid", "dont", "cant", "cannot",
                                                       "shouldnt", "mustnt", "without", "stop", "please"])
    /// "do", "should" and "must" count as avoid words only before "not".
    private static let avoidBeforeNot: Set<String> = canon(["do", "should", "must"])
    private static let leadInVerbs: Set<String> = canon(["use", "using", "let", "allow", "give", "giving"])
    /// Descriptive lead-ins of a sensitivity, as normalised words.
    private static let descriptive: [[String]] = [["dislike"], ["hate"], ["avoid"], ["sensitive", "to"], ["sensitivity", "to"],
                                                  ["afraid", "of"], ["scared", "of"], ["allergic", "to"], ["intolerant", "of"]]
        .map { $0.map(singular) }

    /// The constants are compared with canonical words, so they are reduced the same way.
    private static func canon(_ words: [String]) -> Set<String> { Set(words.map(singular)) }
    private static let comma = ","

    /// The normalised words of `text`.
    static func words(_ text: String) -> [String] { tokens(text).filter { $0 != comma } }

    /// Words with a "," token wherever the text had a comma, semicolon or newline.
    private static func tokens(_ text: String) -> [String] {
        var out = ""
        for ch in text.lowercased() {
            if ch == "'" || ch == "\u{2019}" || ch == "\u{2018}" || ch == "`" { continue }
            if ch == "," || ch == ";" || ch == "\n" { out += " , " }
            else if ch.isLetter || ch.isNumber { out.append(ch) }
            else { out += " " }
        }
        return out.split(separator: " ").map { $0 == "," ? comma : singular(String($0)) }
    }

    /// The target phrases of a Restriction's text, or of a sensitivity's text. Never empty for a text with a
    /// word in it: when nothing is left after removing lead-ins the whole normalised text is the target.
    static func targets(_ text: String, sensitivity: Bool) -> [[String]] {
        let all = tokens(text)
        var start = 0
        if sensitivity { start = skipDescriptive(all, start) }
        start = skipAvoidWords(all, start)
        while start < all.count, leadInVerbs.contains(all[start]) { start += 1 }
        var phrases: [[String]] = []
        var current: [String] = []
        for token in all[start...] {
            if token == comma || token == "or" || token == "and" {
                if !current.isEmpty { phrases.append(current); current = [] }
            } else {
                current.append(token)
            }
        }
        if !current.isEmpty { phrases.append(current) }
        if phrases.isEmpty {
            let whole = words(text)
            return whole.isEmpty ? [] : [whole]
        }
        return phrases
    }

    /// Whether `phrase` appears in `words` as consecutive whole words. An empty phrase never matches.
    static func contains(_ words: [String], _ phrase: [String]) -> Bool {
        guard !phrase.isEmpty, phrase.count <= words.count else { return false }
        for i in 0...(words.count - phrase.count) where Array(words[i..<(i + phrase.count)]) == phrase { return true }
        return false
    }

    /// Reduces a word to one canonical stem so singular and plural forms agree, whichever way the Restriction
    /// and the item spell them: "textures"/"texture", "boxes"/"box", "stories"/"story", "cookies"/"cookie",
    /// "headaches"/"headache", "potatoes"/"potato", "knives"/"knife", "leaves"/"leaf", "buses"/"bus". After the
    /// plural ending goes, a trailing "e" is dropped and a trailing "f" becomes "v". The stem is for comparing
    /// only; it can make two different words equal, which errs on the safe side (more items dropped).
    static func singular(_ w: String) -> String {
        var s = w
        let n = w.count
        if n >= 4, w.hasSuffix("ies") { s = String(w.dropLast(3)) + "y" }
        else if n >= 3, w.hasSuffix("ie") { s = String(w.dropLast(2)) + "y" }
        else if n >= 5, w.hasSuffix("ves") { s = String(w.dropLast(2)) }
        else if n > 4, w.hasSuffix("es"),
                w.hasSuffix("sses") || w.hasSuffix("xes") || w.hasSuffix("zes") || w.hasSuffix("ches") || w.hasSuffix("shes") {
            s = String(w.dropLast(2))
        } else if n > 3, w.hasSuffix("s"), !w.hasSuffix("ss"), !w.hasSuffix("us"), !w.hasSuffix("is") { s = String(w.dropLast(1)) }
        if s.count > 3, s.hasSuffix("e") { s = String(s.dropLast()) }
        if s.count > 2, s.hasSuffix("f") { s = String(s.dropLast()) + "v" }
        return s
    }

    private static func skipDescriptive(_ all: [String], _ from: Int) -> Int {
        var start = from
        var moved = true
        while moved {
            moved = false
            for lead in descriptive where startsWith(all, start, lead) {
                start += lead.count
                moved = true
                break
            }
        }
        return start
    }

    private static func skipAvoidWords(_ all: [String], _ from: Int) -> Int {
        var start = from
        while start < all.count {
            let w = all[start]
            if avoidWords.contains(w) { start += 1 }
            else if avoidBeforeNot.contains(w), start + 1 < all.count, all[start + 1] == "not" { start += 2 }
            else { break }
        }
        return start
    }

    private static func startsWith(_ all: [String], _ start: Int, _ lead: [String]) -> Bool {
        start + lead.count <= all.count && Array(all[start..<(start + lead.count)]) == lead
    }
}
