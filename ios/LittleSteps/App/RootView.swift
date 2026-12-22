import SwiftUI

/// The app's root: the tab shell. In a Debug build, `-screen gallery` opens the component gallery instead,
/// until its Close returns to the tabs.
struct RootView: View {
    #if DEBUG
    @State private var showsGallery = LaunchOptions.current.screen == "gallery"
    #endif

    var body: some View {
        #if DEBUG
        if showsGallery {
            GalleryScreen(onClose: { showsGallery = false })
        } else {
            AppShell()
        }
        #else
        AppShell()
        #endif
    }
}

#Preview {
    RootView()
}
