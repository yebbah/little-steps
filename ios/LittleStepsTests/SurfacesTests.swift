import Accessibility
import Foundation
import SwiftUI
import Testing
@testable import LittleSteps

/// Rules and texts of the surfaces (Story 26.5).
@MainActor
struct SurfacesTests {
    // MARK: Status line

    @Test func postShowsTheMessage() {
        var state = StatusLineState()
        state.post(text: "Review saved.")
        #expect(state.text == "Review saved.")
        #expect(state.undo == nil)
    }

    @Test func postReplacesTheMessage() {
        var state = StatusLineState()
        state.post(text: "A")
        state.post(text: "B")
        #expect(state.text == "B")
    }

    @Test func theFirstNavigationKeepsItAndTheSecondClearsIt() {
        var state = StatusLineState()
        state.post(text: "Review saved.")
        state.noteNavigation()
        #expect(state.text == "Review saved.")
        state.noteNavigation()
        #expect(state.text == nil)
    }

    @Test func aNewPostRestartsTheNavigationCount() {
        var state = StatusLineState()
        state.post(text: "A")
        state.noteNavigation()
        state.post(text: "B")
        state.noteNavigation()
        #expect(state.text == "B")
    }

    @Test func anActionClearsIt() {
        var state = StatusLineState()
        state.post(text: "A", undo: {})
        state.noteAction()
        #expect(state.text == nil)
        #expect(state.undo == nil)
    }

    @Test func undoRunsOnceAndClears() {
        var state = StatusLineState()
        var runs = 0
        state.post(text: "A", undo: { runs += 1 })
        state.performUndo()
        state.performUndo()
        #expect(runs == 1)
        #expect(state.text == nil)
    }

    @Test func theCenterAnnouncesEachPostAtLowPriority() {
        var spoken: [AttributedString] = []
        let center = StatusCenter(announce: { spoken.append($0) })
        center.post(text: "Review saved.")
        #expect(spoken.count == 1)
        #expect(String(spoken[0].characters) == "Review saved.")
        #expect(spoken[0].accessibilitySpeechAnnouncementPriority == .low)
        #expect(center.state.text == "Review saved.")
    }

    @Test func announcementBuilderSetsTextAndLowPriorityQueuedAnnouncement() {
        let spoken = StatusLineText.announcement(for: "Saved")
        #expect(String(spoken.characters) == "Saved")
        #expect(spoken.accessibilitySpeechAnnouncementPriority == .low)
    }

    // MARK: Banner

    @Test func bannersAreNewestFirst() {
        let base = Date(timeIntervalSince1970: 1_000)
        let items = [1, 3, 2].map { BannerItem(text: "t\($0)", posted: base.addingTimeInterval(Double($0))) }
        #expect(BannerRules.ordered(items).map(\.text) == ["t3", "t2", "t1"])
    }

    @Test func equalDatesOrderByIdAndAnEmptyTextFallsBackToTheRegionLabel() {
        let date = Date(timeIntervalSince1970: 5)
        let items = (0..<5).map { BannerItem(text: "t\($0)", posted: date) }
        let expected = items.map(\.id.uuidString).sorted()
        #expect(BannerRules.ordered(items).map(\.id.uuidString) == expected)
        #expect(BannerRules.ordered(items.reversed()).map(\.id.uuidString) == expected)
        #expect(BannerRules.dismissLabel(for: "") == "Notices")
        #expect(BannerRules.dismissLabel(for: "  \n ") == "Notices")
    }

    @Test func dismissLabelUsesTheFirstWords() {
        #expect(BannerRules.firstWords("Your last backup was 9 days ago") == "Your last backup was")
        #expect(BannerRules.dismissLabel(for: "Earlier practice is still open.") == "Dismiss notice: Earlier practice is still")
        #expect(BannerRules.dismissLabel(for: "Short") == "Dismiss notice: Short")
    }

    // MARK: Destructive confirm

    @Test func matchingIsTrimmedAndCaseSensitive() {
        let r = ConfirmRules.requiredWord
        #expect(ConfirmRules.matches("DELETE", required: r))
        #expect(ConfirmRules.matches(" DELETE\n", required: r))
        #expect(!ConfirmRules.matches("delete", required: r))
        #expect(!ConfirmRules.matches("DELET", required: r))
        #expect(!ConfirmRules.matches("DELETE NOW", required: r))
        #expect(!ConfirmRules.matches("", required: r))
    }

    @Test func typedPressOutcomes() {
        let r = ConfirmRules.requiredWord
        #expect(ConfirmRules.pressOutcome(typed: true, text: "DELET", required: r) == .focusFieldAndShowInstruction)
        #expect(ConfirmRules.pressOutcome(typed: true, text: "delete", required: r) == .focusFieldAndShowInstruction)
        #expect(ConfirmRules.pressOutcome(typed: true, text: " DELETE ", required: r) == .confirm)
        #expect(ConfirmRules.pressOutcome(typed: false, text: "", required: r) == .confirm)
    }

    @Test func theConfirmGateFiresOnce() {
        var gate = ConfirmRules.Gate()
        let first = gate.tryFire()
        let second = gate.tryFire()
        let third = gate.tryFire()
        #expect(first)
        #expect(!second)
        #expect(!third)
    }

    @Test func confirmTexts() {
        #expect(Copy.string("confirm.cancel") == "Cancel")
        #expect(Copy.string("confirm.typeDelete") == "Type DELETE to confirm")
        #expect(Copy.string("banner.undo") == "Undo")
    }

    // MARK: Badges

    @Test func badgeTexts() {
        #expect(Copy.string(SourceBadge.Source.careTeam.textKey) == "Care Team")
        #expect(Copy.string(SourceBadge.Source.parentProposed.textKey) == "Proposed by you")
        #expect(Copy.string(AILabel.textKey) == "AI-suggested")
    }
}
