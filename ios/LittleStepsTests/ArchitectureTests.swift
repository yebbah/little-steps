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

    // MARK: Write path and calendar rules (spine AD-4, AD-7)

    /// `@Model` class names and every `var` name declared in each, read from the `Models` files.
    static func modelProperties(in files: [SourceFile]) -> [String: Set<String>] {
        var result: [String: Set<String>] = [:]
        for file in files {
            let segments = stripComments(file.text).components(separatedBy: "@Model").dropFirst()
            for segment in segments {
                guard let name = firstMatch(#"\bclass\s+([A-Z][A-Za-z0-9_]*)"#, in: segment) else { continue }
                result[name, default: []].formUnion(allMatches(#"\bvar\s+([a-z_][A-Za-z0-9_]*)\s*:"#, in: segment))
            }
        }
        return result
    }

    /// Writes to saved models outside `Services`: a context call that inserts, deletes, saves or rolls back;
    /// a `@Bindable` model; an assignment (`=`, `+=`, `-=`, `.append(`) to a stored property of a variable
    /// declared with a `@Model` type in the same file. A draft struct with the same property name is not flagged.
    static func modelWriteViolations(models: [String: Set<String>], files: [SourceFile]) -> [String] {
        var messages: [String] = []
        let typeNames = Set(models.keys)
        for file in files {
            let text = stripComments(file.text)
            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                let at = "\(file.path):\(index + 1)"
                if line.range(of: #"\b(?:modelContext|context)\s*\.\s*(?:insert|delete|save|rollback)\s*\("#, options: .regularExpression) != nil {
                    messages.append("\(at) writes through a context; use a Store")
                }
                if line.range(of: #"@Environment\s*\(\s*\\\.modelContext\s*\)"#, options: .regularExpression) != nil {
                    messages.append("\(at) reads the model context from the environment; read with @Query and write through a Store")
                }
                if let type = firstMatch(#"@Bindable\s+(?:\w+\s+)*var\s+\w+\s*:\s*([A-Z]\w*)"#, in: line), typeNames.contains(type) {
                    messages.append("\(at) binds the saved model \(type) with @Bindable; edit a draft")
                }
            }
            // Variables of a model type (also `for x in <[Model]>`), then assignments to their stored properties.
            var variables: [String: String] = [:]
            var collections: [String: String] = [:]
            for pair in allPairs(#"\b([a-z_]\w*)\s*:\s*([A-Z]\w*)\b"#, in: text) where typeNames.contains(pair.1) {
                variables[pair.0] = pair.1
            }
            for pair in allPairs(#"\b([a-z_]\w*)\s*:\s*\[([A-Z]\w*)\]"#, in: text) where typeNames.contains(pair.1) {
                collections[pair.0] = pair.1
            }
            for pair in allPairs(#"\bfor\s+([a-z_]\w*)\s+in\s+(?:self\.)?([a-z_]\w*)"#, in: text) {
                if let type = collections[pair.1] { variables[pair.0] = type }
            }
            for (variable, type) in variables.sorted(by: { $0.key < $1.key }) {
                for property in (models[type] ?? []).sorted() {
                    let pattern = #"(?<![\w.$])(?:self\.)?"# + variable + #"\??\.\#(property)\s*(?:[+\-]?=(?!=)|\.append\s*\()"#
                    if text.range(of: pattern, options: .regularExpression) != nil {
                        messages.append("\(file.path) sets \(variable).\(property) on the saved model \(type); use a Store")
                    }
                }
            }
        }
        return messages
    }

    /// Date bucketing outside `LittleSteps/Domain/FamilyCalendar.swift` (the path form `swiftFiles(under:)` gives
    /// for the whole app folder): any `Calendar` or `NSCalendar` token, `.dateComponents(`, `startOfDay(`,
    /// `inSameDayAs`. One message per offending line.
    static func calendarViolations(_ files: [SourceFile]) -> [String] {
        let patterns = [#"\bCalendar\b"#, #"\bNSCalendar\b"#, #"\.dateComponents\s*\("#, #"\bstartOfDay\s*\("#, #"\binSameDayAs\b"#]
        return files.filter { $0.path != "LittleSteps/Domain/FamilyCalendar.swift" }.flatMap { file -> [String] in
            stripComments(file.text).components(separatedBy: "\n").enumerated().compactMap { index, line in
                patterns.contains { line.range(of: $0, options: .regularExpression) != nil }
                    ? "\(file.path):\(index + 1) buckets dates with Calendar; use FamilyCalendar" : nil
            }
        }
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        allMatches(pattern, in: text).first
    }

    private static func allMatches(_ pattern: String, in text: String) -> [String] {
        allPairs(pattern, in: text, groups: 1).map { $0.0 }
    }

    private static func allPairs(_ pattern: String, in text: String, groups: Int = 2) -> [(String, String)] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).map { match in
            func group(_ i: Int) -> String {
                guard i <= groups, let r = Range(match.range(at: i), in: text) else { return "" }
                return String(text[r])
            }
            return (group(1), group(2))
        }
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

    @Test func noViewWritesASavedModel() {
        let models = ArchitectureRules.modelProperties(in: ArchitectureRules.swiftFiles(under: root.appendingPathComponent("Models")))
        #expect(models["Family"]?.contains("weekStartRaw") == true)
        let files = ["App", "Features", "Shared"].flatMap { ArchitectureRules.swiftFiles(under: root.appendingPathComponent($0)) }
        let violations = ArchitectureRules.modelWriteViolations(models: models, files: files)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
    }

    @Test func nothingOutsideFamilyCalendarBucketsDates() {
        let files = ArchitectureRules.swiftFiles(under: root)
        #expect(files.contains { $0.path == "LittleSteps/Domain/FamilyCalendar.swift" })
        let violations = ArchitectureRules.calendarViolations(files)
        #expect(violations.isEmpty, "\(violations.joined(separator: "\n"))")
    }

    // MARK: Write path and calendar negative tests

    private static let plantedModels = ["Goal": Set(["title", "notes"])]

    private func writeViolations(_ text: String) -> [String] {
        ArchitectureRules.modelWriteViolations(models: Self.plantedModels,
                                               files: [.init(path: "Features/Goals/V.swift", text: text)])
    }

    @Test func aPlantedContextWriteIsCaught() {
        #expect(writeViolations("modelContext.insert(x)").count == 1)
        #expect(writeViolations("try context.save()").count == 1)
        #expect(writeViolations("context.delete(x)\ncontext.rollback()").count == 2)
        #expect(writeViolations("let n = context.fetch(d)").isEmpty)
    }

    @Test func aPlantedBindableModelIsCaught() {
        #expect(writeViolations("@Bindable var goal: Goal").count == 1)
        #expect(writeViolations("@Bindable var draft: GoalDraft").isEmpty)
    }

    @Test func aPlantedPropertyAssignmentIsCaught() {
        #expect(writeViolations("let goal: Goal\nfunc f() { goal.title = \"x\" }").count == 1)
        #expect(writeViolations("var goal: Goal\ngoal.title += \"x\"").count == 1)
        #expect(writeViolations("let goal: Goal\ngoal.notes.append(\"x\")").count == 1)
        #expect(writeViolations("@Query var goals: [Goal]\nfunc f() { for g in goals { g.title = \"x\" } }").count == 1)
    }

    @Test func readsComparisonsAndDraftsAreNotAssignments() {
        #expect(writeViolations("let goal: Goal\nlet t = goal.title\nif goal.title == \"x\" {}").isEmpty)
        #expect(writeViolations("struct GoalDraft { var title = \"\" }\nvar draft: GoalDraft\ndraft.title = \"x\"").isEmpty)
        #expect(writeViolations("let goal: Goal\n// goal.title = \"x\"").isEmpty)
    }

    @Test func modelPropertiesAreParsedFromModelFiles() {
        let file = ArchitectureRules.SourceFile(path: "Models/Goal.swift", text: "@Model\nfinal class Goal {\n var title: String = \"\"\n var done: Bool { false }\n}")
        #expect(ArchitectureRules.modelProperties(in: [file]) == ["Goal": ["title", "done"]])
    }

    @Test func aPlantedCalendarUseIsCaught() {
        func hits(_ text: String, path: String = "LittleSteps/Features/Today/V.swift") -> Int {
            ArchitectureRules.calendarViolations([.init(path: path, text: text)]).count
        }
        #expect(hits("let c = Calendar(identifier: .gregorian)") == 1)
        #expect(hits("let c = Calendar.current") == 1)
        #expect(hits("let c = Calendar.autoupdatingCurrent") == 1)
        #expect(hits("let c = NSCalendar.current") == 1)
        #expect(hits("x.dateComponents([.day], from: a)") == 1)
        #expect(hits("let d = cal.startOfDay(for: now)") == 1)
        #expect(hits("cal.isDate(a, inSameDayAs: b)") == 1)
        #expect(hits("Calendar.current.startOfDay(for: a)\nlet ok = 1\nCalendar.current") == 2)
        #expect(hits("let c = Calendar.current", path: "LittleSteps/Domain/FamilyCalendar.swift") == 0)
        #expect(hits("let c = Calendar.current", path: "LittleSteps/Features/Other/FamilyCalendar.swift") == 1)
        #expect(hits("// Calendar.current\nlet c = FamilyCalendar()") == 0)
    }

    @Test func selfAndOptionalAssignmentsAreCaught() {
        #expect(writeViolations("let goal: Goal\nfunc f() { self.goal.title = \"x\" }").count == 1)
        #expect(writeViolations("var goal: Goal?\ngoal?.title = \"x\"").count == 1)
        #expect(writeViolations("let goal: Goal\ngoal.title == \"x\"").isEmpty)
    }

    @Test func aModelContextFromTheEnvironmentIsCaught() {
        #expect(writeViolations("@Environment(\\.modelContext) private var modelContext").count == 1)
        #expect(writeViolations("@Environment(\\.dismiss) private var dismiss").isEmpty)
    }
}
