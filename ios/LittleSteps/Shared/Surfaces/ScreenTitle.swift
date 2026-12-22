import SwiftUI

extension EnvironmentValues {
    /// The area whose tab is selected (`today`, `goals`, …). The shell sets it; a `ScreenTitle` of that area
    /// takes VoiceOver focus when it becomes the value.
    @Entry var activeArea: String?
}

/// A screen's one visible heading (DESIGN.md `title`): the screen's `nav.*` or screen text in the `title`
/// type token, with the header trait and the identifier `title.<area>`. It takes VoiceOver focus when its
/// screen appears and whenever its tab becomes the selected one.
struct ScreenTitle: View {
    let textKey: String
    /// The area name: the identifier is `title.<area>`, and the title takes focus when this area's tab is selected.
    let area: String
    /// The tab whose selection gives this title focus; `area` by default. A pushed screen (Settings) names its tab.
    var tab: String?

    @Environment(\.activeArea) private var activeArea
    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        Text(Copy.string(textKey))
            .themeFont(.title)
            .foregroundStyle(Theme.color(.ink))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("title.\(area)")
            .accessibilityFocused($isFocused)
            .onAppear(perform: takeFocus)
            .onChange(of: activeArea) { _, newValue in
                if newValue == (tab ?? area) { takeFocus() }
            }
    }

    /// Toggles the flag off and on, so focus moves even when the flag is still set from last time.
    private func takeFocus() {
        isFocused = false
        Task { @MainActor in isFocused = true }
    }
}
