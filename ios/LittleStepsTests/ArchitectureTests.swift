import Foundation
import Testing

/// Layer rules (spine AD-1), checked on the source tree:
/// - a file in `Domain` imports only Foundation;
/// - a file in `Features/<A>` never names a type declared in `Features/<B>`.
/// The checks are pure functions over file text, so the negative tests feed them planted violations.
enum ArchitectureRules {
    struct SourceFile {
        let path: String
        let text: String
    }

    /// Module names after `import` (also `@testable import`, `import struct X.Y`) in each Domain file,
    /// other than Foundation. Returns one message per violation.
    static func domainImportViolations(_ files: [SourceFile]) -> [String] {
        files.flatMap { file in
            importedModules(in: file.text)
                .filter { $0 != "Foundation" }
                .map { "\(file.path) imports \($0); Domain may import only Foundation" }
        }
    }

    static func importedModules(in text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).compactMap { raw in
            var words = raw.trimmingCharacters(in: .whitespaces).split(separator: " ").map(String.init)
            while let first = words.first, first.hasPrefix("@") { words.removeFirst() }
            guard words.first == "import", words.count >= 2 else { return nil }
            let kinds: Set<String> = ["struct", "class", "enum", "protocol", "typealias", "func", "var", "let", "actor"]
            let target = kinds.contains(words[1]) && words.count >= 3 ? words[2] : words[1]
            return String(target.split(separator: ".").first ?? Substring(target))
        }
    }

    /// Type names declared at any level in a file (`struct`, `class`, `enum`, `protocol`, `actor`, `typealias`).
    static func declaredTypes(in text: String) -> Set<String> {
        let pattern = #"\b(?:struct|class|enum|protocol|actor|typealias)\s+([A-Z][A-Za-z0-9_]*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    /// `files` maps a feature area name to its files. Returns one message per file that names another area's type.
    static func crossFeatureViolations(_ areas: [String: [SourceFile]]) -> [String] {
        // A name can be declared in more than one area (two private `Row` types); a reference counts only
        // when the referencing area does not declare that name itself.
        var owners: [String: Set<String>] = [:]
        for (area, files) in areas {
            for file in files {
                for type in declaredTypes(in: stripComments(file.text)) { owners[type, default: []].insert(area) }
            }
        }
        var messages: [String] = []
        for (area, files) in areas.sorted(by: { $0.key < $1.key }) {
            for file in files {
                let words = identifiers(in: stripComments(file.text))
                for type in words.sorted() {
                    guard let declaredIn = owners[type], !declaredIn.contains(area) else { continue }
                    let others = declaredIn.sorted().map { "Features/\($0)" }.joined(separator: ", ")
                    messages.append("\(file.path) (Features/\(area)) names \(type), declared in \(others)")
                }
            }
        }
        return messages
    }

    static func identifiers(in text: String) -> Set<String> {
        guard let regex = try? NSRegularExpression(pattern: #"\b[A-Z][A-Za-z0-9_]*\b"#) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return Set(regex.matches(in: text, range: range).compactMap { Range($0.range, in: text).map { String(text[$0]) } })
    }

    /// Removes `//` line comments and `/* */` blocks, so a mention in a comment is not a dependency.
    static func stripComments(_ text: String) -> String {
        var out = text.replacingOccurrences(of: #"/\*[\s\S]*?\*/"#, with: "", options: .regularExpression)
        out = out.replacingOccurrences(of: #"//[^\n]*"#, with: "", options: .regularExpression)
        return out
    }

    // MARK: Reading the source tree

    /// `ios/LittleSteps`, found from this file's path (`ios/LittleStepsTests/ArchitectureTests.swift`).
    static func appSourceRoot(from filePath: String = #filePath) -> URL {
        URL(fileURLWithPath: filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("LittleSteps")
    }

    static func swiftFiles(under folder: URL) -> [SourceFile] {
        let fm = FileManager.default
        guard let walker = fm.enumerator(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return walker.compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" }
            .sorted { $0.path < $1.path }
            .compactMap { url in
                (try? String(contentsOf: url, encoding: .utf8)).map {
                    SourceFile(path: url.path.replacingOccurrences(of: folder.deletingLastPathComponent().path + "/", with: ""), text: $0)
                }
            }
    }

    static func featureAreas(under features: URL) -> [String: [SourceFile]] {
        let fm = FileManager.default
        let areas = (try? fm.contentsOfDirectory(at: features, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        var result: [String: [SourceFile]] = [:]
        for area in areas where (try? area.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            result[area.lastPathComponent] = swiftFiles(under: area)
        }
        return result
    }
}

struct ArchitectureTests {
    private let root = ArchitectureRules.appSourceRoot()

    @Test func theSourceTreeIsFound() {
        // Guards against a silent pass: if the path were wrong, every rule below would see no files.
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("App/LittleStepsApp.swift").path))
    }

    @Test func domainImportsOnlyFoundation() {
        let files = ArchitectureRules.swiftFiles(under: root.appendingPathComponent("Domain"))
        let violations = ArchitectureRules.domainImportViolations(files)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
    }

    @Test func noFeatureNamesAnotherFeaturesType() {
        let areas = ArchitectureRules.featureAreas(under: root.appendingPathComponent("Features"))
        let violations = ArchitectureRules.crossFeatureViolations(areas)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
    }

    // MARK: Negative tests: planted violations must be caught

    @Test func aPlantedDomainImportIsCaught() {
        let planted = ArchitectureRules.SourceFile(path: "Domain/Planted.swift", text: "import Foundation\nimport SwiftUI\n")
        #expect(ArchitectureRules.domainImportViolations([planted]) == ["Domain/Planted.swift imports SwiftUI; Domain may import only Foundation"])
    }

    @Test func importForms() {
        let text = "@testable import SwiftData\nimport struct os.Logger\n  import Foundation\n// import UIKit\nlet important = 1"
        #expect(ArchitectureRules.importedModules(in: text) == ["SwiftData", "os", "Foundation"])
    }

    @Test func aPlantedCrossFeatureReferenceIsCaught() {
        let today = ArchitectureRules.SourceFile(path: "Features/Today/TodayView.swift", text: "struct TodayView { let card: GoalCard }")
        let goals = ArchitectureRules.SourceFile(path: "Features/Goals/GoalCard.swift", text: "struct GoalCard {}")
        let violations = ArchitectureRules.crossFeatureViolations(["Today": [today], "Goals": [goals]])
        #expect(violations == ["Features/Today/TodayView.swift (Features/Today) names GoalCard, declared in Features/Goals"])
    }

    @Test func aNameDeclaredInBothAreasIsNotAReference() {
        let today = ArchitectureRules.SourceFile(path: "Features/Today/TodayView.swift", text: "private struct Row {}\nstruct TodayView { let r: Row }")
        let goals = ArchitectureRules.SourceFile(path: "Features/Goals/GoalsView.swift", text: "private struct Row {}\nstruct GoalsView { let r: Row }")
        #expect(ArchitectureRules.crossFeatureViolations(["Today": [today], "Goals": [goals]]).isEmpty)
    }

    @Test func aMentionInACommentIsNotAReference() {
        let today = ArchitectureRules.SourceFile(path: "Features/Today/TodayView.swift", text: "// like GoalCard\n/* GoalCard */ struct TodayView {}")
        let goals = ArchitectureRules.SourceFile(path: "Features/Goals/GoalCard.swift", text: "struct GoalCard {}")
        #expect(ArchitectureRules.crossFeatureViolations(["Today": [today], "Goals": [goals]]).isEmpty)
    }
}
