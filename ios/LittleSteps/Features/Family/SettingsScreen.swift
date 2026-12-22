import SwiftUI

/// Settings, pushed from Family: the theme choice (System, Light or Dark), kept in `Prefs.appearance`.
struct SettingsScreen: View {
    @Environment(StatusCenter.self) private var status
    @AppStorage(Prefs.appearance) private var appearance = Theme.Appearance.system.rawValue

    private static let options: [ChoiceOption<Theme.Appearance>] = [
        ChoiceOption(id: .system, labelKey: "settings.theme.system"),
        ChoiceOption(id: .light, labelKey: "settings.theme.light"),
        ChoiceOption(id: .dark, labelKey: "settings.theme.dark"),
    ]

    private static func labelKey(_ choice: Theme.Appearance) -> String {
        switch choice {
        case .system: "settings.theme.system"
        case .light: "settings.theme.light"
        case .dark: "settings.theme.dark"
        }
    }

    private var selection: Binding<Theme.Appearance?> {
        Binding(
            get: { Theme.Appearance(stored: appearance) },
            set: { choice in
                guard let choice, choice != Theme.Appearance(stored: appearance) else { return }
                appearance = choice.rawValue
                status.post(text: Copy.string("settings.themeChanged", Copy.string(Self.labelKey(choice))))
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                ScreenTitle(textKey: "screen.settings.title", area: "settings", tab: "family")
                    .lsStatusLine(status)
                Text(Copy.string("screen.settings.intro"))
                    .themeFont(.body)
                    .foregroundStyle(Theme.color(.ink))
                    .fixedSize(horizontal: false, vertical: true)
                ChoiceChips(legendKey: "settings.theme", options: Self.options, selection: selection)
            }
            .padding(.horizontal, Theme.spacing.marginMobile)
            .padding(.vertical, Theme.spacing.s4)
        }
        .background(Theme.color(.floor))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { SettingsScreen() }.environment(StatusCenter())
}
