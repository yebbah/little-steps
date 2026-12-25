import SwiftUI

/// The app's root: the tab shell, or first the consent cards (and the Family step) when there is no Family or its consent version is old. In a Debug build, `-screen gallery` opens the component gallery instead and
/// `-screen data` the demo data screen, until their Close returns to the tabs. With `-demo-data` the "Demo data"
/// label shows above every screen.
struct RootView: View {
    @Environment(FamilyStore.self) private var familyStore
    /// The gate's decision, read from the store on appear and again after a re-consent is saved. Nil until read.
    @State private var gate: ConsentGate?
    /// The consent given on the cards this launch, before the Family exists. In memory only: a killed app loses it.
    @State private var heldConsent: HeldConsent?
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

    /// The consent cards for no Family or an old consent version, the Family step once consent is held, else the
    /// tabs. Story 3.3 folds the decision into `LaunchRoute` and adds the tour.
    @ViewBuilder private var content: some View {
        switch gate {
        case nil:
            Theme.color(.floor).ignoresSafeArea().onAppear { gate = familyStore.consentGate(held: heldConsent) }
        case .consent:
            ConsentFlow(familyStore: familyStore,
                        onHeld: { held in
                            heldConsent = held
                            gate = familyStore.consentGate(held: held)
                        },
                        onRecorded: { gate = familyStore.consentGate(held: heldConsent) })
        case .familyStep:
            if let heldConsent {
                FamilyStepView(familyStore: familyStore, held: heldConsent,
                               onCreated: { gate = familyStore.consentGate(held: heldConsent) })
            } else {
                Theme.color(.floor).ignoresSafeArea().onAppear { gate = familyStore.consentGate(held: nil) }
            }
        case .tabs:
            AppShell()
        }
    }
}

#Preview {
    let container = LittleStepsApp.makeContainer(inMemory: true)
    let store = StoreContext(container.mainContext)
    RootView().environment(FamilyStore(store)).environment(GoalStore(store))
}
