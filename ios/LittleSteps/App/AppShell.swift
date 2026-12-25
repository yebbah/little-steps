import SwiftUI
import UIKit

/// The five areas, in tab order. `symbol` is the line drawing; the tab bar shows its filled variant when selected.
enum AppTab: String, CaseIterable, Identifiable {
    case today, goals, activities, share, family

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .today: "nav.today"
        case .goals: "nav.goals"
        case .activities: "nav.activities"
        case .share: "nav.share"
        case .family: "nav.family"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max"
        case .goals: "flag"
        case .activities: "puzzlepiece"
        case .share: "square.and.arrow.up"
        case .family: "house"
        }
    }
}

/// The system tab bar with the five areas, the one Status line, and the appearance probe (Debug only).
struct AppShell: View {
    @State private var selection: AppTab = .today
    @State private var status = StatusCenter()

    init() { _ = Self.tabBarStyled }

    /// The selection, noting a navigation when the person picks another tab. A tab change is a navigation and
    /// a deliberate action, and no post causes one, so the grace does not apply: it clears the message. (The
    /// system tab bar may not pass its taps to the root gesture.)
    private var chosen: Binding<AppTab> {
        Binding(
            get: { selection },
            set: { newValue in
                guard newValue != selection else { return }
                selection = newValue
                status.noteNavigation()
                status.noteAction()
            }
        )
    }

    var body: some View {
        TabView(selection: chosen) {
            Tab(Copy.string(AppTab.today.titleKey), systemImage: AppTab.today.symbol, value: AppTab.today) { TodayScreen() }
            Tab(Copy.string(AppTab.goals.titleKey), systemImage: AppTab.goals.symbol, value: AppTab.goals) { GoalsScreen() }
            Tab(Copy.string(AppTab.activities.titleKey), systemImage: AppTab.activities.symbol, value: AppTab.activities) { ActivitiesScreen() }
            Tab(Copy.string(AppTab.share.titleKey), systemImage: AppTab.share.symbol, value: AppTab.share) { ShareScreen() }
            Tab(Copy.string(AppTab.family.titleKey), systemImage: AppTab.family.symbol, value: AppTab.family) { FamilyScreen() }
        }
        .environment(status)
        .environment(\.activeArea, selection.rawValue)
        .simultaneousGesture(TapGesture().onEnded { status.noteAction(at: .now) })
        #if DEBUG
        .overlay(alignment: .topLeading) { AppearanceProbe() }
        #endif
    }

    /// DESIGN.md `tab-bar`: `card` background, a 1pt `outline` top edge, selected `action` at weight 800,
    /// unselected `ink-soft` at 600. The system draws the indicator where it allows one.
    /// Evaluated once, on first use: the global appearance is set once, not on every re-evaluation of the shell.
    private static let tabBarStyled: Bool = {
        styleTabBar()
        return true
    }()

    private static func styleTabBar() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Theme.color(.card))
        appearance.shadowColor = UIColor(Theme.color(.outline))
        let size = UIFont.preferredFont(forTextStyle: .caption2).pointSize
        func style(_ item: UITabBarItemAppearance) {
            item.normal.iconColor = UIColor(Theme.color(.inkSoft))
            item.normal.titleTextAttributes = [
                .foregroundColor: UIColor(Theme.color(.inkSoft)),
                .font: UIFont.systemFont(ofSize: size, weight: Theme.weightScale(600).uiKit),
            ]
            item.selected.iconColor = UIColor(Theme.color(.action))
            item.selected.titleTextAttributes = [
                .foregroundColor: UIColor(Theme.color(.action)),
                .font: UIFont.systemFont(ofSize: size, weight: Theme.weightScale(800).uiKit),
            ]
        }
        style(appearance.stackedLayoutAppearance)
        style(appearance.inlineLayoutAppearance)
        style(appearance.compactInlineLayoutAppearance)
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}

#if DEBUG
/// An invisible element whose value is the colour scheme the shell resolved ("light" or "dark"), so the
/// tour can check that the stored appearance choice takes effect.
private struct AppearanceProbe: View {
    @Environment(\.colorScheme) private var colorScheme
    private static let dark = "dark"
    private static let light = "light"

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("appearance-probe")
            .accessibilityValue(colorScheme == .dark ? Self.dark : Self.light)
            .allowsHitTesting(false)
    }
}
#endif

#Preview {
    let container = LittleStepsApp.makeContainer(inMemory: true)
    let store = StoreContext(container.mainContext)
    AppShell().environment(FamilyStore(store)).environment(GoalStore(store))
}
