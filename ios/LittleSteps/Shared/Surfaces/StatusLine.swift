import Accessibility
import Observation
import SwiftUI

/// The Status line's rules (EXPERIENCE › Status line): one message that replaces the last, survives the
/// navigation its own action caused, then clears on the next navigation or the next user action. No timer.
struct StatusLineState {
    private(set) var text: String?
    private(set) var undo: (() -> Void)?
    private var navigations = 0
    private var posted: Date?

    /// A tap or other action within this many seconds after a post does not clear it: the action that posted
    /// the message is itself still being handled.
    static let actionGrace: TimeInterval = 0.5

    var hasMessage: Bool { text != nil }

    /// Shows `text` (with an optional Undo), replacing any current message.
    mutating func post(text: String, undo: (() -> Void)? = nil, at now: Date = .now) {
        self.text = text
        self.undo = undo
        navigations = 0
        posted = now
    }

    /// A navigation happened. The first one after a post keeps the message; a later one clears it.
    mutating func noteNavigation() {
        guard text != nil else { return }
        navigations += 1
        if navigations > 1 { clear() }
    }

    /// The next user action clears the message.
    mutating func noteAction() { clear() }

    /// A user action at `now`. It clears a message posted more than `actionGrace` seconds earlier; the tap
    /// that posted the message (or one right after it) leaves it in place.
    mutating func noteAction(at now: Date) {
        guard let posted else { return }
        let elapsed = now.timeIntervalSince(posted)
        // A clock that moved backwards (negative elapsed time) counts as past the grace.
        if elapsed > Self.actionGrace || elapsed < 0 { clear() }
    }

    /// Runs Undo once and clears the message. Does nothing without a message or an Undo.
    mutating func performUndo() {
        let action = undo
        clear()
        action?()
    }

    private mutating func clear() {
        text = nil
        undo = nil
        navigations = 0
        posted = nil
    }
}

/// The observable holder screens share: wraps `StatusLineState` and announces each post.
@Observable
final class StatusCenter {
    private(set) var state = StatusLineState()
    @ObservationIgnored private let announce: (AttributedString) -> Void

    init(announce: @escaping (AttributedString) -> Void = { AccessibilityNotification.Announcement($0).post() }) {
        self.announce = announce
    }

    func post(text: String, undo: (() -> Void)? = nil) {
        state.post(text: text, undo: undo)
        announce(StatusLineText.announcement(for: text))
    }

    func noteNavigation() { state.noteNavigation() }
    func noteAction() { state.noteAction() }
    func noteAction(at now: Date) { state.noteAction(at: now) }
    func performUndo() { state.performUndo() }
}

enum StatusLineText {
    /// The announcement for a posted message: queued (priority `.low`, the non-deprecated form of the queue attribute), so VoiceOver speaks it after the screen title.
    static func announcement(for text: String) -> AttributedString {
        var spoken = AttributedString(text)
        spoken.accessibilitySpeechAnnouncementPriority = .low
        return spoken
    }
}

/// DESIGN.md `status-line`: card fill, 1pt `outline` border, `md` radius, `body-sm` ink text, no icon, no
/// animation, and an optional quiet Undo at the end. Wraps (Undo moves below) at accessibility sizes.
struct StatusLineView: View {
    let text: String
    var onUndo: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.spacing.s1))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.spacing.s2))
        layout {
            Text(text)
                .themeFont(.bodySm)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let onUndo {
                Button(action: onUndo) { Text(Copy.string("banner.undo")) }
                    .buttonStyle(.lsQuiet)
            }
        }
        .padding(.horizontal, Theme.spacing.s4)
        .padding(.vertical, Theme.spacing.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.md))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius.md).stroke(Theme.color(.outline), lineWidth: Theme.line.outline) }
        .accessibilityElement(children: .contain)
    }
}

/// Puts the center's Status line directly under the modified content (the screen's title and banners).
struct StatusLinePlacement: ViewModifier {
    let center: StatusCenter

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s2) {
            content
            if let text = center.state.text {
                StatusLineView(text: text, onUndo: center.state.undo == nil ? nil : { center.performUndo() })
            }
        }
    }
}

extension View {
    /// Shows the Status line under this view (put it on the title and banners block).
    func lsStatusLine(_ center: StatusCenter) -> some View {
        modifier(StatusLinePlacement(center: center))
    }
}
