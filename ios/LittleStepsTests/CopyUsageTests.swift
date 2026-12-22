import Foundation
import Testing

/// Source scan (Story 26.3, `App/` from 26.6): app, feature and shared UI code shows only catalog text. In SwiftUI a literal in
/// `Text("…")` is already a localisation key, so the rule is that the literal *is* a catalog key. Like
/// `ThemeUsageRules`, the rules are pure functions over file text so the negative tests can plant violations.
enum CopyUsageRules {
    typealias SourceFile = ArchitectureRules.SourceFile

    /// Calls whose first argument is shown to the person, read by VoiceOver, or looked up as a key.
    private static let heads = [
        #"(?<![A-Za-z0-9_])(?:Text|Button|Label|Toggle|Section|TextField|Picker|NavigationLink|Menu|Link|LabeledContent|ProgressView|LocalizedStringKey|NSLocalizedString)\("#,
        #"(?<![A-Za-z0-9_])String\(localized:"#,
        #"\.(?:navigationTitle|accessibilityLabel|accessibilityHint|accessibilityValue|help|alert|confirmationDialog)\("#,
    ].joined(separator: "|")

    /// `Features/Gallery/` is the Debug-only component gallery (Story 26.6); no other folder is exempt.
    static func isExempt(_ path: String) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        guard let i = parts.firstIndex(of: "Features"), i + 1 < parts.count else { return false }
        return parts[i + 1] == "Gallery"
    }

    private static func inScope(_ path: String) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        return (parts.contains("App") || parts.contains("Features") || parts.contains("Shared")) && !isExempt(path)
    }

    private struct Literal {
        var start: Int, end: Int            // `end` is just after the closing delimiter
        var text: String
        var raw = false, interpolated = false, multiline = false
    }

    /// The string literal starting at `index` (`"…"`, `#"…"#`, `"""…"""`), or nil when none starts there.
    private static func literal(_ c: [Character], at index: Int) -> Literal? {
        var i = index
        var hashes = 0
        while i < c.count, c[i] == "#" { hashes += 1; i += 1 }
        guard i < c.count, c[i] == "\"" else { return nil }
        let multiline = i + 2 < c.count && c[i + 1] == "\"" && c[i + 2] == "\""
        i += multiline ? 3 : 1
        let bodyStart = i
        let closing = String(repeating: "\"", count: multiline ? 3 : 1) + String(repeating: "#", count: hashes)
        var lit = Literal(start: index, end: index, text: "", raw: hashes > 0, multiline: multiline)
        while i < c.count {
            if String(c[i..<min(i + closing.count, c.count)]) == closing {
                lit.text = String(c[bodyStart..<i]); lit.end = i + closing.count
                return lit
            }
            if !multiline, c[i] == "\n" { break }
            if c[i] == "\\", String(c[(i + 1)..<min(i + 1 + hashes, c.count)]) == String(repeating: "#", count: hashes) {
                let after = i + 1 + hashes
                if after < c.count, c[after] == "(" {
                    lit.interpolated = true
                    i = skipInterpolation(c, from: after + 1)
                    continue
                }
                i = after + 1
                continue
            }
            i += 1
        }
        lit.text = String(c[bodyStart..<min(i, c.count)]); lit.end = i
        return lit
    }

    /// Index after the `)` that closes an interpolation whose `(` was just before `from`.
    private static func skipInterpolation(_ c: [Character], from: Int) -> Int {
        var depth = 1
        var i = from
        while i < c.count, depth > 0 {
            if let nested = literal(c, at: i) { i = nested.end; continue }
            if c[i] == "(" { depth += 1 } else if c[i] == ")" { depth -= 1 }
            i += 1
        }
        return i
    }

    private static func skipSpace(_ c: [Character], _ index: Int) -> Int {
        var i = index
        while i < c.count, c[i] == " " || c[i] == "\t" || c[i] == "\n" { i += 1 }
        return i
    }

    /// Literals in the call that starts at `from` (just after its `(`): in the first argument only, or in
    /// every argument. Literals inside `{ }` closures are not arguments to show and are skipped.
    private static func literals(_ c: [Character], from: Int, firstOnly: Bool) -> [Literal] {
        var found: [Literal] = []
        var depth = 0, braces = 0
        var i = from
        while i < c.count {
            if let lit = literal(c, at: i) {
                if braces == 0 { found.append(lit) }
                i = lit.end
                continue
            }
            switch c[i] {
            case "(", "[": depth += 1
            case ")", "]": if depth == 0 { return found }; depth -= 1
            case "{": braces += 1
            case "}": braces -= 1; if braces < 0 { return found }
            case ",": if firstOnly, depth == 0, braces == 0 { return found }
            default: break
            }
            i += 1
        }
        return found
    }

    /// `file:line: message` for each violation. `keys` is the set of catalog keys.
    static func violations(_ files: [SourceFile], keys: Set<String>) -> [String] {
        var messages: [String] = []
        for file in files where inScope(file.path) {
            let source = ThemeUsageRules.blankComments(file.text)
            let chars = Array(source)
            func line(_ offset: Int) -> Int { chars[..<offset].filter { $0 == "\n" }.count + 1 }
            // One message per literal; an inner call (`Copy.string` in `Text(`) comes later in the source and names itself.
            var byOffset: [Int: String] = [:]
            func scan(pattern: String, allArguments: Bool) {
                guard let regex = try? NSRegularExpression(pattern: pattern) else { return }
                for match in regex.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                    guard let range = Range(match.range, in: source) else { continue }
                    let head = String(source[range])
                    var start = skipSpace(chars, source.distance(from: source.startIndex, to: range.upperBound))
                    if head == "Text(", String(chars[start...].prefix(9)) == "verbatim:" {
                        let arg = skipSpace(chars, start + 9)
                        if literal(chars, at: arg) != nil { byOffset[arg] = "\(file.path):\(line(arg)): Text(verbatim:) with a literal" }
                        continue
                    }
                    if head == "String(localized:" { start = skipSpace(chars, start) }
                    for lit in literals(chars, from: start, firstOnly: !allArguments) {
                        let at = "\(file.path):\(line(lit.start)):"
                        let next = skipSpace(chars, lit.end)
                        var before = lit.start - 1
                        while before >= 0, chars[before] == " " || chars[before] == "\t" || chars[before] == "\n" { before -= 1 }
                        let ends = next < chars.count && (chars[next] == "," || chars[next] == ")")
                            && before >= 0 && (chars[before] == "(" || chars[before] == "," || chars[before] == ":")
                        if lit.multiline { byOffset[lit.start] = "\(at) multi-line literal in \(head)" }
                        else if lit.raw { byOffset[lit.start] = "\(at) raw string literal in \(head) is never a catalog key" }
                        else if lit.interpolated { byOffset[lit.start] = "\(at) interpolated literal \"\(lit.text)\" in \(head)" }
                        else if !keys.contains(lit.text) { byOffset[lit.start] = "\(at) \"\(lit.text)\" in \(head) is not a catalog key" }
                        else if !ends { byOffset[lit.start] = "\(at) \"\(lit.text)\" in \(head) is combined with other code (concatenation or a condition)" }
                    }
                }
            }
            scan(pattern: heads, allArguments: false)
            scan(pattern: #"\bCopy\.string\("#, allArguments: true)
            messages += byOffset.values
        }
        return messages.sorted()
    }
}

struct CopyUsageTests {
    private typealias SourceFile = ArchitectureRules.SourceFile
    private static let keys: Set<String> = ["nav.today", "confirm.share", "status.reviewSaved"]

    private func scan(_ text: String, path: String = "LittleSteps/Features/Today/V.swift") -> [String] {
        CopyUsageRules.violations([SourceFile(path: path, text: text)], keys: Self.keys)
    }

    @Test func theAppSourceShowsOnlyCatalogText() throws {
        let catalog = try #require(CatalogFile.load(), "the catalog was not found")
        let files = ArchitectureRules.swiftFiles(under: ArchitectureRules.appSourceRoot())
        #expect(files.contains { $0.path.hasSuffix("Shared/Copy.swift") }, "the source tree was not found")
        let violations = CopyUsageRules.violations(files, keys: catalog.keys)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
    }

    // MARK: Negative tests: each rule catches a planted violation

    @Test func aPlantedLiteralNamesFileAndLine() {
        #expect(scan("struct V {\n  var body: some View {\n    Text(\"Hello\")\n  }\n}")
                == ["LittleSteps/Features/Today/V.swift:3: \"Hello\" in Text( is not a catalog key"])
    }

    @Test func everyShowingCallIsCheckedAndNamesItself() {
        let calls: [(code: String, head: String)] = [
            ("Text(\"Hello\")", "Text("), ("Button(\"Hello\") {}", "Button("),
            ("Label(\"Hello\", systemImage: \"x\")", "Label("), ("Toggle(\"Hello\", isOn: $on)", "Toggle("),
            ("Section(\"Hello\") {}", "Section("), ("TextField(\"Hello\", text: $t)", "TextField("),
            ("Picker(\"Hello\", selection: $s) {}", "Picker("), ("NavigationLink(\"Hello\") {}", "NavigationLink("),
            ("Menu(\"Hello\") {}", "Menu("), ("Link(\"Hello\", destination: u)", "Link("),
            ("LabeledContent(\"Hello\") {}", "LabeledContent("), ("ProgressView(\"Hello\")", "ProgressView("),
            ("v.navigationTitle(\"Hello\")", ".navigationTitle("), ("v.accessibilityLabel(\"Hello\")", ".accessibilityLabel("),
            ("v.accessibilityHint(\"Hello\")", ".accessibilityHint("), ("v.accessibilityValue(\"Hello\")", ".accessibilityValue("),
            ("v.help(\"Hello\")", ".help("), ("v.alert(\"Hello\", isPresented: $b) {}", ".alert("),
            ("v.confirmationDialog(\"Hello\", isPresented: $b) {}", ".confirmationDialog("),
            ("LocalizedStringKey(\"Hello\")", "LocalizedStringKey("), ("String(localized: \"Hello\")", "String(localized:"),
            ("NSLocalizedString(\"Hello\", comment: \"\")", "NSLocalizedString("), ("Copy.string(\"Hello\")", "Copy.string("),
            ("Text(Copy.string(\"Hello\"))", "Copy.string("),
        ]
        for (code, head) in calls {
            for folder in ["Features/Today", "Shared"] {
                let found = scan("let v = \(code)", path: "LittleSteps/\(folder)/V.swift")
                #expect(found.count == 1, "\(code) in \(folder): \(found)")
                #expect(found.first?.contains("\"Hello\" in \(head) is not a catalog key") == true, "\(code) should name \(head): \(found)")
            }
        }
    }

    @Test func everyLiteralPassedToCopyStringMustBeAKey() {
        #expect(scan("let s = Copy.string(\"nav.nope\", name)") == ["LittleSteps/Features/Today/V.swift:1: \"nav.nope\" in Copy.string( is not a catalog key"])
        #expect(scan("let s = Copy.string(\"status.reviewSaved\")").isEmpty)
        #expect(scan("let s = Copy.string(\"confirm.share\", \"Bubbles\")")
                == ["LittleSteps/Features/Today/V.swift:1: \"Bubbles\" in Copy.string( is not a catalog key"])
        #expect(scan("let s = Copy.string(\"confirm.share\", \"nav.today\")").isEmpty, "a key as a later argument is allowed")
        #expect(scan("let s = Copy.string(\"confirm.share\", 3, count, name.uppercased())").isEmpty, "numbers and expressions are allowed")
    }

    @Test func aRawStringIsNeverAKey() {
        #expect(scan("Text(#\"Hello\"#)") == ["LittleSteps/Features/Today/V.swift:1: raw string literal in Text( is never a catalog key"])
        #expect(scan("Text(#\"nav.today\"#)").count == 1)
        #expect(scan("let s = Copy.string(\"confirm.share\", #\"x\"#)").count == 1)
    }

    @Test func aLiteralCombinedWithOtherCodeFails() {
        #expect(scan("Text(\"nav.today\" + name)").count == 1)
        #expect(scan("Text(name + \"nav.today\")").count == 1)
        #expect(scan("Text(flag ? \"nav.today\" : \"confirm.share\")").count == 1, "a condition hides a literal")
        #expect(scan("Text(flag ? \"Hello\" : \"nav.today\")").count == 1)
        #expect(scan("let s = Copy.string(\"nav.today\" + x)").count == 1)
        #expect(scan("Text(\"nav.today\" )").isEmpty, "a space before the closing parenthesis is fine")
        #expect(scan("Button(\n    \"nav.today\",\n    role: .cancel\n) {}").isEmpty)
    }

    @Test func verbatimWithALiteralAlwaysFails() {
        #expect(scan("Text(verbatim: \"nav.today\")") == ["LittleSteps/Features/Today/V.swift:1: Text(verbatim:) with a literal"])
        #expect(scan("Text(verbatim: name)").isEmpty)
    }

    @Test func anInterpolatedOrMultilineLiteralAlwaysFails() {
        #expect(scan("Text(\"nav.today \\(name)\")").count == 1)
        #expect(scan("Button(\"\\(name)\") {}").count == 1)
        #expect(scan("let s = Copy.string(\"nav.\\(name)\")").count == 1)
        #expect(scan("Text(\"\\(f(\"nested\"))\")").count == 1)
        #expect(scan("Text(\"\"\"\nnav.today\n\"\"\")").count == 1)
    }

    @Test func aKeyPasses() {
        #expect(scan("Text(\"nav.today\")\nButton(\"confirm.share\") {}\nText(Copy.string(\"status.reviewSaved\"))").isEmpty)
        #expect(scan("Text(name)\nLabel(title, systemImage: \"star\")").isEmpty, "a non-literal first argument is not a literal")
        #expect(scan("Button(action: { log(\"tapped\") }) { Text(\"nav.today\") }").isEmpty, "literals in closures are not shown text")
        #expect(scan("Picker(\"nav.today\", selection: $s) { Text(\"confirm.share\").tag(1) }").isEmpty)
        #expect(scan("v.alert(\"nav.today\", isPresented: $b) { Button(\"confirm.share\") {} }").isEmpty)
    }

    @Test func aMentionInACommentIsNotAViolation() {
        #expect(scan("// Text(\"Hello\")\n/* Button(\"Hi\") */\nlet x = 1").isEmpty)
    }

    @Test func theGalleryFolderIsExemptAndNothingElseIs() {
        let planted = "Text(\"Hello\")"
        #expect(scan(planted, path: "LittleSteps/Features/Gallery/G.swift").isEmpty)
        #expect(scan(planted, path: "LittleSteps/Features/GalleryX/G.swift").count == 1)
        #expect(scan(planted, path: "LittleSteps/Features/Today/Gallery/G.swift").count == 1)
        #expect(scan(planted, path: "LittleSteps/Shared/Gallery/G.swift").count == 1)
        #expect(CopyUsageRules.isExempt("LittleSteps/Features/Gallery/G.swift"))
        #expect(!CopyUsageRules.isExempt("LittleSteps/Features/Goals/G.swift"))
    }

    @Test func theAppFolderIsScanned() {
        #expect(scan("Text(\"Hello\")", path: "LittleSteps/App/V.swift")
                == ["LittleSteps/App/V.swift:1: \"Hello\" in Text( is not a catalog key"])
        #expect(scan("Text(\"nav.today\")", path: "LittleSteps/App/V.swift").isEmpty)
    }

    @Test func otherLayersAreNotScanned() {
        for folder in ["Models", "Services", "Domain", "Resources"] {
            #expect(scan("Text(\"Hello\")", path: "LittleSteps/\(folder)/V.swift").isEmpty, "\(folder)")
        }
    }
}
