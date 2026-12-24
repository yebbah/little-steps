import SwiftUI

/// The app's root: the tab shell, or the consent cards first when the Family's consent version is old. In a Debug build, `-screen gallery` opens the component gallery instead and
/// `-screen data` the demo data screen, until their Close returns to the tabs. With `-demo-data` the "Demo data"
/// label shows above every screen.
struct RootView: View {
    @Environment(FamilyStore.self) private var familyStore
    /// The gate's decision, read from the store on appear and again after a re-consent is saved. Nil until read.
    @State private var gate: ConsentGate?
    #if DEBUG
    @State private var showsGallery = LaunchOptions.current.screen == "gallery"
    @State private var showsData = LaunchOptions.current.screen == "data"
    #endif

    var body: some View {
        #if DEBUG
        Group {
            if showsGallery {
                GalleryScreen(onClose: { showsGallery = false })
            } else if showsData {
                DataScreen(onClose: { showsData = false })
            } else {
                content
            }
        }
        .demoLabel()
        #else
        content
        #endif
    }

    /// The consent cards while a Family exists with an old consent version, else the tabs. The fresh-install
    /// path (cards, then the Family step) comes with Stories 3.2 and 3.3.
    @ViewBuilder private var content: some View {
        switch gate {
        case nil:
            Theme.color(.floor).ignoresSafeArea().onAppear { gate = familyStore.consentGate }
        case .consent:
            ConsentFlow(familyStore: familyStore, onHeld: { _ in }, onRecorded: { gate = familyStore.consentGate })
        case .tabs:
            AppShell()
        }
    }
}

#Preview {
    let container = LittleStepsApp.makeContainer(inMemory: true)
    RootView().environment(FamilyStore(StoreContext(container.mainContext)))
}
