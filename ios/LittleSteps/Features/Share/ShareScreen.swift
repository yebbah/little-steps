import SwiftUI

/// The Share tab's placeholder: its title, the Status line and a line about what will be here.
struct ShareScreen: View {
    @Environment(StatusCenter.self) private var status

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing.s4) {
                    ScreenTitle(textKey: "nav.share", area: "share")
                        .lsStatusLine(status)
                    Text(Copy.string("screen.share.intro"))
                        .themeFont(.body)
                        .foregroundStyle(Theme.color(.ink))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Theme.spacing.marginMobile)
                .padding(.vertical, Theme.spacing.s4)
            }
            .background(Theme.color(.floor))
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

#Preview {
    ShareScreen().environment(StatusCenter())
}
