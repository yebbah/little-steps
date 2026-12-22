import Foundation
import SwiftUI
import Testing
@testable import LittleSteps
import UIKit

/// The Theme tokens must equal DESIGN.md (Story 26.2). The document is read from the repository.
struct ThemeTokenTests {
    private let doc = DesignDoc.load()
    private let colorsFolder = ArchitectureRules.appSourceRoot()
        .appendingPathComponent("Resources/Assets.xcassets/Colors")

    @Test func designDocIsFound() throws {
        let doc = try #require(doc, "DESIGN.md was not found from \(DesignDoc.url().path)")
        #expect(doc.section("colors").flat.count > 60)
        #expect(doc.section("typography").nested.count == 9)
    }

    // MARK: Colours

    /// Light token name → (light hex, dark hex), from DESIGN.md.
    private func designColors() throws -> [String: (light: String, dark: String)] {
        let flat = try #require(doc).section("colors").flat
        var result: [String: (String, String)] = [:]
        let orphans = flat.keys.filter { $0.hasSuffix("-dark") && flat[String($0.dropLast(5))] == nil }
        #expect(orphans.isEmpty, "DESIGN.md -dark colours without a light twin: \(orphans.sorted())")
        for (name, value) in flat where !name.hasSuffix("-dark") {
            result[name] = (value.uppercased(), (flat[name + "-dark"] ?? "<missing>").uppercased())
        }
        return result
    }

    /// `#RRGGBB` or `#RRGGBBAA` from a colour set's `components`.
    private func hex(_ entry: [String: Any]) -> String? {
        guard let color = entry["color"] as? [String: Any], let c = color["components"] as? [String: String] else { return nil }
        func byte(_ key: String) -> Int? {
            guard let s = c[key] else { return nil }
            if s.hasPrefix("0x") { return Int(s.dropFirst(2), radix: 16) }
            return Double(s).map { Int(($0 * 255).rounded()) }
        }
        guard let r = byte("red"), let g = byte("green"), let b = byte("blue"), let a = byte("alpha") else { return nil }
        return String(format: "#%02X%02X%02X", r, g, b) + (a == 255 ? "" : String(format: "%02X", a))
    }

    private func setHexes(_ name: String) -> (light: String, dark: String)? {
        let url = colorsFolder.appendingPathComponent("\(name).colorset/Contents.json")
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let colors = json["colors"] as? [[String: Any]] else { return nil }
        let dark = colors.first { ($0["appearances"] as? [[String: String]])?.contains { $0["value"] == "dark" } == true }
        let light = colors.first { $0["appearances"] == nil }
        guard let l = light.flatMap(hex), let d = dark.flatMap(hex) else { return nil }
        return (l, d)
    }

    @Test func everyDesignColourHasAColourSetWithTheSameValues() throws {
        var problems: [String] = []
        for (name, expected) in try designColors().sorted(by: { $0.key < $1.key }) {
            guard let actual = setHexes(name) else { problems.append("\(name): no colour set or unreadable"); continue }
            if actual.light != expected.light { problems.append("\(name): light is \(actual.light), DESIGN.md says \(expected.light)") }
            if actual.dark != expected.dark { problems.append("\(name): dark is \(actual.dark), DESIGN.md says \(expected.dark)") }
        }
        #expect(problems.isEmpty, "\(problems.joined(separator: "\n"))")
    }

    @Test func thereAreNoExtraColourSets() throws {
        let expected = Set(try designColors().keys)
        let found = Set(((try? FileManager.default.contentsOfDirectory(atPath: colorsFolder.path)) ?? [])
            .filter { $0.hasSuffix(".colorset") }.map { String($0.dropLast(".colorset".count)) })
        #expect(found.subtracting(expected).isEmpty, "colour sets not in DESIGN.md: \(found.subtracting(expected).sorted())")
        #expect(!found.isEmpty)
    }

    @Test func accentColorIsTheActionColour() throws {
        let url = ArchitectureRules.appSourceRoot().appendingPathComponent("Resources/Assets.xcassets/AccentColor.colorset/Contents.json")
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let colors = try #require(json["colors"] as? [[String: Any]])
        let light = colors.first { $0["appearances"] == nil }.flatMap(hex)
        let dark = colors.first { ($0["appearances"] as? [[String: String]])?.contains { $0["appearance"] == "luminosity" && $0["value"] == "dark" } == true }.flatMap(hex)
        let flat = try #require(doc).section("colors").flat
        #expect(light == flat["action"]?.uppercased())
        #expect(dark == flat["action-dark"]?.uppercased())
    }

    @Test func colorTokenCasesEqualTheDesignTokenSet() throws {
        let expected = Set(try designColors().keys)
        let actual = Set(Theme.ColorToken.allCases.map(\.rawValue))
        #expect(actual.subtracting(expected).isEmpty, "tokens not in DESIGN.md: \(actual.subtracting(expected).sorted())")
        #expect(expected.subtracting(actual).isEmpty, "DESIGN.md tokens without a case: \(expected.subtracting(actual).sorted())")
    }

    @Test func tokensResolveInTheAppBundleInLightAndDark() throws {
        for token in Theme.ColorToken.allCases {
            let expected = try #require(setHexes(token.rawValue), "\(token.rawValue) has no colour set")
            for (style, want) in [(UIUserInterfaceStyle.light, expected.light), (.dark, expected.dark)] {
                let ui = try #require(UIColor(named: token.rawValue, in: .main, compatibleWith: nil)?
                    .resolvedColor(with: UITraitCollection(userInterfaceStyle: style)),
                                      "\(token.rawValue) is not in the app's asset catalog")
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                ui.getRed(&r, green: &g, blue: &b, alpha: &a)
                let got = String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
                    + (Int((a * 255).rounded()) == 255 ? "" : String(format: "%02X", Int((a * 255).rounded())))
                #expect(got == want, "\(token.rawValue) \(style == .dark ? "dark" : "light") resolves to \(got), expected \(want)")
            }
        }
    }

    // MARK: Type

    @Test func typeTokensEqualDesignTypography() throws {
        let doc = try #require(doc)
        let tokens = doc.section("typography").nested
        let styles = doc.textStyles()
        #expect(Set(tokens.keys) == Set(Theme.TypeToken.allCases.map(\.rawValue)))
        #expect(styles.count == 9, "text styles parsed from DESIGN.md: \(styles)")
        for token in Theme.TypeToken.allCases {
            let spec = try #require(tokens[token.rawValue], "\(token.rawValue) missing in DESIGN.md")
            let name = token.rawValue
            #expect(DesignDoc.points(spec["fontSize"] ?? "") == Double(token.size), "\(name) size")
            #expect(Int(spec["fontWeight"] ?? "") == token.weight, "\(name) weight")
            #expect(Double(spec["lineHeight"] ?? "") == Double(token.lineHeight), "\(name) line height")
            let tracking = (spec["letterSpacing"] ?? "0em").replacingOccurrences(of: "em", with: "")
            #expect(Double(tracking) == Double(token.letterSpacing), "\(name) letter spacing")
            #expect(styles[name] == token.textStyle.rawValue, "\(name) text style: DESIGN.md \(styles[name] ?? "nil"), code \(token.textStyle.rawValue)")
        }
    }

    @Test func everyTokenGrowsWithDynamicType() {
        for token in Theme.TypeToken.allCases {
            #expect(token.scaledSize(for: .accessibility5) > token.scaledSize(for: .large), "\(token.rawValue)")
            #expect(token.scaledSize(for: .xSmall) < token.scaledSize(for: .large), "\(token.rawValue)")
        }
        #expect(Theme.TypeToken.body.scaledSize(for: .large) == Theme.TypeToken.body.size)
    }

    @Test func lineSpacingAndTrackingFollowTheToken() {
        let body = Theme.TypeToken.body
        let natural = UIFont.systemFont(ofSize: body.scaledSize(for: .large), weight: Theme.weightScale(body.weight).uiKit).lineHeight
        #expect(abs(body.lineSpacing(for: .large) + natural - body.size * body.lineHeight) < 0.001)
        #expect(abs(Theme.TypeToken.display.tracking(for: .large) - 36 * -0.02) < 0.001)
        #expect(Theme.TypeToken.meta.tracking(for: .large) == 0)
        for token in Theme.TypeToken.allCases {
            for size in DynamicTypeSize.allCases {
                #expect(token.lineSpacing(for: size) >= 0, "\(token.rawValue) at \(size)")
            }
        }
    }

    // MARK: Spacing, radius, targets

    @Test func spacingRadiusAndTargetsEqualDesign() throws {
        let doc = try #require(doc)
        let spacing = doc.section("spacing").flat
        let rounded = doc.section("rounded").flat
        func pt(_ map: [String: String], _ key: String) -> Double? { map[key].flatMap(DesignDoc.points) }

        let expectedSpacing: [(String, CGFloat)] = [
            ("1", Theme.spacing.s1), ("2", Theme.spacing.s2), ("3", Theme.spacing.s3), ("4", Theme.spacing.s4),
            ("5", Theme.spacing.s5), ("6", Theme.spacing.s6), ("7", Theme.spacing.s7),
            ("gutter", Theme.spacing.gutter), ("margin-mobile", Theme.spacing.marginMobile), ("content-max", Theme.spacing.contentMax),
            ("target-min", Theme.target.min), ("button-height", Theme.target.button), ("mark-target", Theme.target.mark),
            ("outline-width", Theme.line.outline), ("focus-width", Theme.line.focus), ("focus-offset", Theme.line.focusOffset),
        ]
        for (key, value) in expectedSpacing { #expect(pt(spacing, key) == Double(value), "spacing \(key)") }
        // Deferred to Story 26.6 (tab bar).
        let deferred: Set<String> = ["nav-indicator-width", "nav-indicator-height"]
        let unchecked = Set(spacing.keys).subtracting(expectedSpacing.map(\.0)).subtracting(deferred)
        #expect(unchecked.isEmpty, "DESIGN.md spacing keys not in Theme: \(unchecked.sorted())")

        let expectedRadius: [(String, CGFloat)] = [
            ("sm", Theme.radius.sm), ("md", Theme.radius.md), ("lg", Theme.radius.lg), ("xl", Theme.radius.xl), ("full", Theme.radius.full),
        ]
        for (key, value) in expectedRadius { #expect(pt(rounded, key) == Double(value), "radius \(key)") }
        let uncheckedRadius = Set(rounded.keys).subtracting(expectedRadius.map(\.0))
        #expect(uncheckedRadius.isEmpty, "DESIGN.md rounded keys not in Theme: \(uncheckedRadius.sorted())")
    }

    // MARK: Appearance

    @Test func appearanceMapsToAColorScheme() {
        #expect(Theme.Appearance(stored: "dark").colorScheme == .dark)
        #expect(Theme.Appearance(stored: "light").colorScheme == .light)
        #expect(Theme.Appearance(stored: "system").colorScheme == nil)
        #expect(Theme.Appearance(stored: "sepia").colorScheme == nil)
        #expect(Theme.Appearance(stored: "").colorScheme == nil)
        #expect(Theme.Appearance.allCases.map(\.rawValue) == ["system", "light", "dark"])
        #expect(Prefs.appearance == "appearance")
    }
}
