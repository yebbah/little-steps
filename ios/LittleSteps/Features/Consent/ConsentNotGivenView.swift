import SwiftUI

/// The "Consent not given" state: the plain sentence and "Read the cards". Nothing else opens.
struct ConsentNotGivenView: View {
    let onRead: () -> Void

    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s4) {
            Text(Copy.string("consent.notGiven"))
                .themeFont(.body)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("consent.notGiven")
                .accessibilityFocused($isFocused)
            Button(action: onRead) { Text(Copy.string("consent.readCards")) }
                .buttonStyle(.lsPrimary(fullWidth: true))
                .accessibilityIdentifier("consent.readCards")
        }
        .onAppear {
            isFocused = false
            Task { @MainActor in isFocused = true }
        }
    }
}
