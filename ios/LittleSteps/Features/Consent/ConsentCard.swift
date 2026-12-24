import SwiftUI

/// One consent card: "n of 3" with the heading (one header element that takes VoiceOver focus when the card
/// shows), then the body. No checkboxes; each card reads on its own.
struct ConsentCard: View {
    let number: Int
    let total: Int
    let headingKey: String
    let bodyKey: String

    @AccessibilityFocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s3) {
            VStack(alignment: .leading, spacing: Theme.spacing.s1) {
                Text(Copy.string("consent.progress", number, total))
                    .themeFont(.meta)
                    .foregroundStyle(Theme.color(.inkSoft))
                    .fixedSize(horizontal: false, vertical: true)
                Text(Copy.string(headingKey))
                    .themeFont(.title)
                    .foregroundStyle(Theme.color(.ink))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("consent.heading")
            .accessibilityFocused($isFocused)
            Text(Copy.string(bodyKey))
                .themeFont(.body)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            // Off then on, so focus moves even when the flag is still set from the last card.
            isFocused = false
            Task { @MainActor in isFocused = true }
        }
    }
}
