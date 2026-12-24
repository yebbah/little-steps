import SwiftUI

/// Where the Family tab can go from here.
enum FamilyRoute: Hashable {
    case settings
}

/// The Family tab's placeholder: its title, the Status line, what will be here, and the way to Settings.
struct FamilyScreen: View {
    @Environment(StatusCenter.self) private var status
    @State private var path: [FamilyRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                    ScreenTitle(textKey: "nav.family", area: "family")
                        .lsStatusLine(status)
                    Text(Copy.string("screen.family.intro"))
                        .themeFont(.body)
                        .foregroundStyle(Theme.color(.ink))
                        .fixedSize(horizontal: false, vertical: true)
                    Button { path.append(.settings) } label: { Text(Copy.string("settings.open")) }
                        .buttonStyle(.lsSecondary)
                }
                .padding(.horizontal, Theme.spacing.marginMobile)
                .padding(.vertical, Theme.spacing.s4)
            }
            .background(Theme.color(.floor))
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: FamilyRoute.self) { route in
                switch route {
                case .settings: SettingsScreen()
                }
            }
        }
        .onChange(of: path) { old, new in
            status.noteNavigation()
            // Going back is a deliberate action; the grace keeps a message the same action just posted.
            if new.count < old.count { status.noteAction(at: .now) }
        }
    }
}

#Preview {
    let container = LittleStepsApp.makeContainer(inMemory: true)
    FamilyScreen().environment(StatusCenter()).environment(FamilyStore(StoreContext(container.mainContext)))
}
