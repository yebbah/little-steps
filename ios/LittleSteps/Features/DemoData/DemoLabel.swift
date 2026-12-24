#if DEBUG
import SwiftUI

/// The persistent "Demo data" label (Story 27.6): text, not colour alone, read by VoiceOver, from the catalog.
struct DemoLabel: View {
    static let identifier = "demo.label"

    var body: some View {
        Text(Copy.string("demo.label"))
            .themeFont(.meta)
            .foregroundStyle(Theme.color(.ink))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Theme.spacing.s3)
            .padding(.vertical, Theme.spacing.s1)
            .background(Theme.color(.attentionSoft), in: Capsule())
            .overlay { Capsule().stroke(Theme.color(.outlineStrong), lineWidth: Theme.line.outline) }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, Theme.spacing.marginMobile)
            .accessibilityIdentifier(Self.identifier)
    }
}

extension View {
    /// Shows the label above this view while `-demo-data` is on; changes nothing otherwise. `RootView` applies it
    /// once, to the root only: a sheet or full-screen cover is a separate presentation, so each one must apply it too.
    @ViewBuilder
    func demoLabel(_ isOn: Bool = LaunchOptions.current.demoData) -> some View {
        if isOn {
            safeAreaInset(edge: .top) { DemoLabel() }
        } else {
            self
        }
    }
}
#endif
