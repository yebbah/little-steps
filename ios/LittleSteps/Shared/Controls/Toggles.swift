import SwiftUI

/// The Helpful toggle: a choice chip labelled "Helpful", with the check glyph when on. `subject` is the
/// thing it is about (a tip), so VoiceOver reads "Helpful: <subject>".
struct HelpfulToggle: View {
    let subject: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(ControlText.helpfulText())
                .themeFont(.label)
                .fontWeight(Theme.weightScale(isOn ? 800 : 600).swiftUI)
        }
        .toggleStyle(ChipToggleStyle())
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { Text(ControlText.helpfulLabel(subject: subject)) }
                .accessibilityInputLabels([ControlText.helpfulText(), ControlText.helpfulLabel(subject: subject)])
        }
    }
}

/// The toggle's plain look: text (and a glyph) in one colour, at least 48pt high.
private struct PlainToggleStyle: ToggleStyle {
    let color: Theme.ColorToken

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .foregroundStyle(Theme.color(color))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.spacing.s3)
                .frame(minWidth: Theme.target.min, minHeight: Theme.target.min)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The Favourite toggle (DESIGN.md `favourite-toggle`): `heart` and "Favourite" when off; `heart.fill` and
/// bold "Favourite ✓" when on. VoiceOver reads "Favourite <subject>" with the toggle state.
struct FavouriteToggle: View {
    let subject: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: Theme.spacing.s2) {
                Image(systemName: isOn ? "heart.fill" : "heart").accessibilityHidden(true)
                Text(ControlText.favouriteText(isOn: isOn))
                    .fontWeight(isOn ? Theme.weightScale(800).swiftUI : Theme.weightScale(600).swiftUI)
            }
            .themeFont(.label)
        }
        .toggleStyle(PlainToggleStyle(color: .action))
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { Text(ControlText.favouriteLabel(subject: subject)) }
                .accessibilityInputLabels([ControlText.favouriteText(isOn: isOn), ControlText.favouriteLabel(subject: subject)])
        }
        .lsAnimation(value: isOn)
    }
}

/// The Hide toggle: quiet text, "Hide" off and "Hidden ✓" on.
struct HideToggle: View {
    let subject: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(ControlText.hideText(isOn: isOn)).themeFont(.label)
        }
        .toggleStyle(PlainToggleStyle(color: .inkSoft))
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { Text(ControlText.hideLabel(subject: subject)) }
                .accessibilityInputLabels([ControlText.hideText(isOn: isOn), ControlText.hideLabel(subject: subject)])
        }
        .lsAnimation(value: isOn)
    }
}
