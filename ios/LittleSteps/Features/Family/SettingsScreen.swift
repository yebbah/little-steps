import SwiftUI

/// Settings, pushed from Family: the display name, the week start, and the theme choice (System, Light or Dark, kept in `Prefs.appearance`).
struct SettingsScreen: View {
    @Environment(FamilyStore.self) private var familyStore

    var body: some View { SettingsContent(familyStore: familyStore) }
}

private struct SettingsContent: View {
    @Environment(StatusCenter.self) private var status
    @State private var model: SettingsModel
    @AppStorage(Prefs.appearance) private var appearance = Theme.Appearance.system.rawValue

    init(familyStore: FamilyStore) { _model = State(initialValue: SettingsModel(familyStore: familyStore)) }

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

    private static func dayKey(_ day: Weekday) -> String {
        switch day {
        case .monday: "weekday.monday"
        case .tuesday: "weekday.tuesday"
        case .wednesday: "weekday.wednesday"
        case .thursday: "weekday.thursday"
        case .friday: "weekday.friday"
        case .saturday: "weekday.saturday"
        case .sunday: "weekday.sunday"
        }
    }

    private var weekStartOptions: [ChoiceOption<Weekday>] {
        model.weekStartDays.map { ChoiceOption(id: $0, labelKey: Self.dayKey($0)) }
    }

    private var weekStartSelection: Binding<Weekday?> {
        Binding(
            get: { model.weekStart },
            set: { choice in
                guard let choice else { return }
                show(model.chooseWeekStart(choice))
            }
        )
    }

    private func show(_ outcome: SettingsModel.Outcome) {
        switch outcome {
        case .nothing: break
        case .nameSaved: status.post(text: Copy.string("settings.nameSaved"))
        case .weekStartChanged(let day):
            status.post(text: Copy.string("settings.weekStartChanged", Copy.string(Self.dayKey(day))))
        case .failed: status.post(text: Copy.string("settings.saveFailed"))
        }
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
                if model.hasCaregiver {
                    VStack(alignment: .leading, spacing: Theme.spacing.s3) {
                        Text(Copy.string("settings.displayName"))
                            .themeFont(.label)
                            .foregroundStyle(Theme.color(.ink))
                            .accessibilityAddTraits(.isHeader)
                        LabeledTextField(labelKey: "name.label", text: $model.name, errorKey: model.nameErrorKey,
                                         autocapitalization: .words)
                            .accessibilityIdentifier("settings.name")
                            .onSubmit { show(model.saveName()) }
                        Button { show(model.saveName()) } label: { Text(Copy.string("settings.saveName")) }
                            .buttonStyle(.lsPrimary(fullWidth: true))
                            .accessibilityIdentifier("settings.saveName")
                    }
                }
                ChoiceChips(legendKey: "settings.weekStart", options: weekStartOptions, selection: weekStartSelection)
                ChoiceChips(legendKey: "settings.theme", options: Self.options, selection: selection)
            }
            .padding(.horizontal, Theme.spacing.marginMobile)
            .padding(.vertical, Theme.spacing.s4)
        }
        .background(Theme.color(.floor))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.load() }
    }
}

#Preview {
    let container = LittleStepsApp.makeContainer(inMemory: true)
    NavigationStack { SettingsScreen() }.environment(StatusCenter())
        .environment(FamilyStore(StoreContext(container.mainContext)))
}
