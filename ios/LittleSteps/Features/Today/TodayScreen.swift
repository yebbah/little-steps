import SwiftUI

/// What Today says first.
enum TodayContent {
    /// The first-run line while the Family has no Goals, else the intro.
    static func introKey(goalCount: Int) -> String { goalCount == 0 ? "empty.firstGoal" : "screen.today.intro" }
}

/// The Today tab: its title, the Status line and a line about what is here (the first-run line until a Goal exists).
struct TodayScreen: View {
    @Environment(StatusCenter.self) private var status
    @Environment(GoalStore.self) private var goalStore
    @State private var goalCount = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                    ScreenTitle(textKey: "nav.today", area: "today")
                        .lsStatusLine(status)
                    Text(Copy.string(TodayContent.introKey(goalCount: goalCount)))
                        .themeFont(.body)
                        .foregroundStyle(Theme.color(.ink))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Theme.spacing.marginMobile)
                .padding(.vertical, Theme.spacing.s4)
            }
            .background(Theme.color(.floor))
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { goalCount = goalStore.goalCount }
        }
    }
}

#Preview {
    let container = LittleStepsApp.makeContainer(inMemory: true)
    TodayScreen().environment(StatusCenter()).environment(GoalStore(StoreContext(container.mainContext)))
}
