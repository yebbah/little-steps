import SwiftUI

/// The app's root. Story 26.6 replaces the body with the tab shell; the identifier stays so the tour can find it.
struct RootView: View {
    var body: some View {
        Text("LittleSteps")
            .font(.largeTitle)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("root")
    }
}

#Preview {
    RootView()
}
