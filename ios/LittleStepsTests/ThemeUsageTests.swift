import Foundation
import Testing

/// Source scan (Story 26.2): feature code takes spacing, radius, size and colour from `Theme`, and nothing
/// has a shadow (DESIGN.md › Elevation). Like `ArchitectureRules`, the rules are pure functions over file
/// text so the negative tests can feed them planted violations.
enum ThemeUsageRules {
    typealias SourceFile = ArchitectureRules.SourceFile

    /// A numeric literal that is not part of a name (`12`, `0.5`; not `s2` or `Theme.spacing.s2`).
    private static let number = #"(?<![A-Za-z0-9_.])\d+(?:\.\d+)?"#

    /// Rules for `Features/` and `Shared/` outside `Shared/Theme/`: message and pattern.
    private static let literalRules: [(message: String, pattern: String)] = [
        ("numeric literal in .padding(", #"\.padding\([^)]*"# + number),
        ("numeric literal in .cornerRadius(", #"\.cornerRadius\([^)]*"# + number),
        ("numeric literal in cornerRadius:", #"cornerRadius:\s*"# + number),
        ("numeric literal in spacing:", #"\bspacing:\s*"# + number),
        ("numeric literal in .frame(", #"\.frame\([^)]*"# + number),
        ("numeric literal in .font(.system(size:", #"\.font\(\s*\.system\(\s*size:\s*"# + number),
        ("colour literal Color(white:", #"\bColor\(white:"#),
        ("colour literal UIColor(white:", #"\bUIColor\(white:"#),
        ("colour literal Color(red:", #"\bColor\(red:"#),
        ("colour literal Color(hue:", #"\bColor\(hue:"#),
        ("colour literal UIColor(red:", #"\bUIColor\(red:"#),
        ("colour literal Color(#colorLiteral", #"\bColor\(#colorLiteral"#),
    ]

    /// Comments removed, newlines kept, so a reported line number is the real one.
    static func blankComments(_ text: String) -> String {
        var out = text
        for pattern in [#"/\*[\s\S]*?\*/"#, #"//[^\n]*"#] {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            for match in regex.matches(in: out, range: NSRange(out.startIndex..., in: out)).reversed() {
                guard let range = Range(match.range, in: out) else { continue }
                out.replaceSubrange(range, with: String(out[range].filter { $0 == "\n" }))
            }
        }
        return out
    }

    private static func isThemeFolder(_ path: String) -> Bool { path.contains("/Shared/Theme/") || path.hasPrefix("Shared/Theme/") }
    private static func isControl(_ path: String) -> Bool { path.contains("Shared/Controls/") }
    private static func isFeatureOrShared(_ path: String) -> Bool {
        ["/Features/", "/Shared/", "Features/", "Shared/"].contains { path.contains($0) } && !isThemeFolder(path)
    }

    /// `file:line: message` for each violation.
    static func violations(_ files: [SourceFile]) -> [String] {
        var messages: [String] = []
        for file in files {
            let text = blankComments(file.text)
            var rules: [(message: String, pattern: String)] = [("shadow is not allowed (flat design)", #"\.shadow\("#)]
            if isFeatureOrShared(file.path) { rules += literalRules }
            if isControl(file.path), !file.path.hasSuffix("/Motion.swift"), !file.path.hasPrefix("Motion.swift") {
                rules += [("animate through .lsAnimation (Reduce Motion), not .animation( or withAnimation", #"\.animation\(|\bwithAnimation\b"#)]
            }
            for rule in rules {
                guard let regex = try? NSRegularExpression(pattern: rule.pattern) else { continue }
                for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    guard let range = Range(match.range, in: text) else { continue }
                    let line = text[..<range.lowerBound].filter { $0 == "\n" }.count + 1
                    messages.append("\(file.path):\(line): \(rule.message)")
                }
            }
        }
        return messages
    }
}

struct ThemeUsageTests {
    private typealias SourceFile = ArchitectureRules.SourceFile
    private func scan(_ path: String, _ text: String) -> [String] {
        ThemeUsageRules.violations([SourceFile(path: path, text: text)])
    }

    @Test func theAppSourceHasNoShadowsOrLiterals() {
        let root = ArchitectureRules.appSourceRoot()
        let files = ArchitectureRules.swiftFiles(under: root)
        #expect(files.contains { $0.path.hasSuffix("Shared/Theme/Theme.swift") }, "the source tree was not found")
        let violations = ThemeUsageRules.violations(files)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
    }

    // MARK: Negative tests: each rule catches a planted violation

    @Test func aPlantedShadowIsCaughtEverywhere() {
        let text = "struct V {\n  var body: some View {\n    Text(\"x\").shadow(radius: 2)\n  }\n}"
        #expect(scan("LittleSteps/Features/Today/V.swift", text) == ["LittleSteps/Features/Today/V.swift:3: shadow is not allowed (flat design)"])
        #expect(scan("LittleSteps/Shared/Theme/V.swift", text).count == 1)
        #expect(scan("LittleSteps/App/V.swift", text).count == 1)
    }

    @Test func plantedLiteralsAreCaught() {
        let cases: [(String, String)] = [
            (".padding(12)", "numeric literal in .padding("),
            (".padding(.horizontal, 16)", "numeric literal in .padding("),
            (".cornerRadius(8)", "numeric literal in .cornerRadius("),
            ("RoundedRectangle(cornerRadius: 8)", "numeric literal in cornerRadius:"),
            ("VStack(spacing: 8)", "numeric literal in spacing:"),
            (".frame(width: 44, height: 44)", "numeric literal in .frame("),
            (".frame(minHeight: 48.5)", "numeric literal in .frame("),
            ("Color(red: 0.1, green: 0.2, blue: 0.3)", "colour literal Color(red:"),
            (".font(.system(size: 17))", "numeric literal in .font(.system(size:"),
            ("Color(white: 0.5)", "colour literal Color(white:"),
            ("UIColor(white: 0.5, alpha: 1)", "colour literal UIColor(white:"),
            ("Color(hue: 0.5, saturation: 1, brightness: 1)", "colour literal Color(hue:"),
            ("UIColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 1)", "colour literal UIColor(red:"),
            ("Color(#colorLiteral(red: 1, green: 0, blue: 0, alpha: 1))", "colour literal Color(#colorLiteral"),
        ]
        for (code, message) in cases {
            for folder in ["Features/Goals", "Shared"] {
                let path = "LittleSteps/\(folder)/V.swift"
                #expect(scan(path, "let v = \(code)") == ["\(path):1: \(message)"], "\(code) in \(folder)")
            }
        }
    }

    @Test func themeUseAndLayoutWithoutLiteralsPass() {
        let text = """
        VStack(spacing: Theme.spacing.s2) {
            Text("x").padding(Theme.spacing.s4).padding(.horizontal)
        }
        .frame(minHeight: Theme.target.min, maxWidth: .infinity)
        .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.md))
        """
        #expect(scan("LittleSteps/Features/Today/V.swift", text).isEmpty)
    }

    @Test func aControlMayNotAnimateOutsideTheMotionHelper() {
        let message = "animate through .lsAnimation (Reduce Motion), not .animation( or withAnimation"
        let path = "LittleSteps/Shared/Controls/V.swift"
        #expect(scan(path, "v.animation(.easeIn, value: x)") == ["\(path):1: \(message)"])
        #expect(scan(path, "withAnimation { x = 1 }") == ["\(path):1: \(message)"])
        #expect(scan("LittleSteps/Shared/Controls/Motion.swift", "content.animation(a, value: v)").isEmpty)
        #expect(scan("LittleSteps/Features/Today/V.swift", "v.animation(.easeIn, value: x)").isEmpty)
    }

    @Test func theThemeFolderMayUseLiterals() {
        #expect(scan("LittleSteps/Shared/Theme/Theme.swift", "static let s1: CGFloat = 4\nlet c = Color(red: 1, green: 0, blue: 0)\n.padding(12)").isEmpty)
    }

    @Test func otherLayersMayUseLiterals() {
        #expect(scan("LittleSteps/App/V.swift", ".padding(12)").isEmpty)
    }

    @Test func aMentionInACommentIsNotAViolation() {
        let text = "// .padding(12) and .shadow(radius: 2)\n/* Color(red: 1, green: 0, blue: 0)\n */\nlet x = 1"
        #expect(scan("LittleSteps/Features/Today/V.swift", text).isEmpty)
    }

    @Test func lineNumbersSurviveBlockComments() {
        let text = "/* a\nb\nc */\n.padding(4)"
        #expect(scan("LittleSteps/Shared/V.swift", text) == ["LittleSteps/Shared/V.swift:4: numeric literal in .padding("])
    }
}
