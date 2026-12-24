import SwiftUI

/// The app's root: the tab shell. In a Debug build, `-screen gallery` opens the component gallery instead and
/// `-screen data` the demo data screen, until their Close returns to the tabs. With `-demo-data` the "Demo data"
/// label shows above every screen.
struct RootView: View {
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
                AppShell()
            }
        }
        .demoLabel()
        #else
        AppShell()
        #endif
    }
}

#Preview {
    RootView()
}
