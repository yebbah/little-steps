import SwiftUI
import Testing
import UIKit
@testable import LittleSteps

/// The tab shell's rules (Story 26.6): the screen launch option, the Status line's action grace, the tab
/// order and Bold Text. The walk itself is in the LittleStepsTour scheme.
struct ShellTests {
    // MARK: Launch options

    @Test func theScreenArgumentIsReadInDebug() {
        #if DEBUG
        #expect(LaunchOptions(arguments: ["app", "-screen", "gallery"]).screen == "gallery")
        #expect(LaunchOptions(arguments: ["app", "-inMemoryStore", "-screen", "gallery"]).inMemoryStore)
        #else
        #expect(LaunchOptions(arguments: ["app", "-screen", "gallery"]).screen == nil)
        #endif
        #expect(LaunchOptions(arguments: ["app"]).screen == nil)
        #expect(LaunchOptions(arguments: ["app", "-screen"]).screen == nil, "a flag with no value is ignored")
        #expect(LaunchOptions(arguments: ["app", "-screen", "-inMemoryStore"]).screen == nil, "the next flag is not a screen name")
    }

    // MARK: Status line action grace

    @Test func theGraceIsHalfASecond() {
        #expect(StatusLineState.actionGrace == 0.5)
    }

    @Test func aTapWithinTheGraceKeepsTheMessage() {
        let posted = Date(timeIntervalSince1970: 1_000)
        var state = StatusLineState()
        state.post(text: "Theme set to Dark.", at: posted)
        state.noteAction(at: posted)
        #expect(state.text == "Theme set to Dark.")
        state.noteAction(at: posted.addingTimeInterval(StatusLineState.actionGrace))
        #expect(state.text == "Theme set to Dark.", "exactly at the grace is still inside it")
    }

    @Test func aTapAfterTheGraceClearsTheMessage() {
        let posted = Date(timeIntervalSince1970: 1_000)
        var state = StatusLineState()
        state.post(text: "Theme set to Dark.", undo: {}, at: posted)
        state.noteAction(at: posted.addingTimeInterval(StatusLineState.actionGrace + 0.01))
        #expect(state.text == nil)
        #expect(state.undo == nil)
    }

    @Test func aClockThatMovedBackwardsClearsTheMessage() {
        let posted = Date(timeIntervalSince1970: 1_000)
        var state = StatusLineState()
        state.post(text: "Saved.", at: posted)
        state.noteAction(at: posted.addingTimeInterval(-60))
        #expect(state.text == nil)
    }

    @Test func anActionWithNoMessageDoesNothing() {
        var state = StatusLineState()
        state.noteAction(at: .now)
        #expect(state.text == nil)
    }

    @Test func theCenterAppliesTheGrace() {
        let center = StatusCenter(announce: { _ in })
        center.post(text: "Saved.")
        center.noteAction(at: .now)
        #expect(center.state.text == "Saved.")
        center.noteAction(at: .now.addingTimeInterval(StatusLineState.actionGrace + 1))
        #expect(center.state.text == nil)
    }

    // MARK: Tabs

    @Test func theTabsAreInOrderWithLineIcons() {
        #expect(AppTab.allCases.map(\.titleKey) == ["nav.today", "nav.goals", "nav.activities", "nav.share", "nav.family"])
        #expect(AppTab.allCases.map(\.symbol) == ["sun.max", "flag", "puzzlepiece", "square.and.arrow.up", "house"])
        #expect(AppTab.allCases.allSatisfy { !$0.symbol.hasSuffix(".fill") && UIImage(systemName: $0.symbol) != nil })
        #expect(AppTab.allCases.allSatisfy { Copy.string($0.titleKey).hasPrefix("[") == false })
    }

    // MARK: Bold Text (#224)

    /// The width of a themed sample under the given legibility weight.
    @MainActor
    private func width(of token: Theme.TypeToken, weight: LegibilityWeight) -> CGFloat {
        let view = Text("Little steps, every day, at your own pace")
            .themeFont(token)
            .fixedSize()
            .environment(\.legibilityWeight, weight)
        let host = UIHostingController(rootView: view)
        return host.sizeThatFits(in: CGSize(width: 10_000, height: 10_000)).width
    }

    /// `.themeFont(.body)` is wider under Bold Text than regular, so `ThemeFontModifier` needs no step-up of its
    /// own: the system already bumps the weight of a font made with `.system(size:weight:)`.
    @MainActor
    @Test func boldTextMakesBodyTextWider() {
        let regular = width(of: .body, weight: .regular)
        let bold = width(of: .body, weight: .bold)
        #expect(bold > regular, "body is not wider under Bold Text (\(bold) vs \(regular))")
    }

    /// The lighter tokens (400 to 600) widen too. The 700 and 800 tokens are left out: for `display`, `title`
    /// and `section-label` the system does not change the width, as they are already at or near the top.
    @MainActor
    @Test func theLighterTokensWidenUnderBoldText() {
        for token in Theme.TypeToken.allCases where token.weight < 700 {
            let regular = width(of: token, weight: .regular)
            let bold = width(of: token, weight: .bold)
            #expect(bold > regular, "\(token) is not wider under Bold Text (\(bold) vs \(regular))")
        }
    }
}
