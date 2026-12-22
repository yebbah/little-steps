import Foundation

/// DESIGN.md read from the repository (found from this file's path, like `ArchitectureRules`), so the
/// token tests compare the code with the document and not with a copy of it.
struct DesignDoc {
    let text: String

    /// `<repo>/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md`.
    static func url(from filePath: String = #filePath) -> URL {
        URL(fileURLWithPath: filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md")
    }

    static func load() -> DesignDoc? {
        (try? String(contentsOf: url(), encoding: .utf8)).map(DesignDoc.init)
    }

    /// The YAML front matter (up to the closing `---` on its own line).
    var frontMatter: String {
        String(text.components(separatedBy: "\n---\n").first ?? "")
    }

    /// Top-level section `name:` of the front matter: its two-space entries as `key: value` (quotes removed),
    /// and for entries with children, the four-space entries under that key.
    func section(_ name: String) -> (flat: [String: String], nested: [String: [String: String]]) {
        var flat: [String: String] = [:]
        var nested: [String: [String: String]] = [:]
        var inSection = false
        var current: String?
        for raw in frontMatter.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(raw)
            if line == "\(name):" { inSection = true; continue }
            guard inSection else { continue }
            if let first = line.first, first != " ", first != "#" { break }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let indent = line.prefix(while: { $0 == " " }).count
            guard let colon = trimmed.firstIndex(of: ":") else { continue }
            let key = Self.unquote(String(trimmed[..<colon]))
            let value = Self.unquote(String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces))
            if indent == 2 {
                current = key
                if !value.isEmpty { flat[key] = value }
            } else if indent == 4, let current {
                nested[current, default: [:]][key] = value
            }
        }
        return (flat, nested)
    }

    /// The type token → Dynamic Type text style mapping from the Typography section's bullet
    /// ``- Every token scales … `display` → Large Title, … `section-label` and `meta` → Footnote.``
    func textStyles() -> [String: String] {
        guard let line = text.components(separatedBy: "\n").first(where: { $0.hasPrefix("- Every token scales") }),
              let regex = try? NSRegularExpression(pattern: #"((?:`[a-z-]+`(?: and )?)+) → (Large Title|Title [13]|Body|Callout|Subheadline|Footnote)"#)
        else { return [:] }
        var map: [String: String] = [:]
        for match in regex.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
            guard let tokens = Range(match.range(at: 1), in: line), let style = Range(match.range(at: 2), in: line) else { continue }
            for token in line[tokens].split(separator: "`").map(String.init) where token != " and " {
                map[token] = String(line[style])
            }
        }
        return map
    }

    /// Points from a `16px` / `2.25rem` value (1rem = 16pt).
    static func points(_ value: String) -> Double? {
        if value.hasSuffix("rem") { return Double(value.dropLast(3)).map { $0 * 16 } }
        if value.hasSuffix("px") { return Double(value.dropLast(2)) }
        return nil
    }

    private static func unquote(_ value: String) -> String {
        var v = value
        if v.count >= 2, let f = v.first, f == "'" || f == "\"", v.last == f { v = String(v.dropFirst().dropLast()) }
        return v
    }
}
