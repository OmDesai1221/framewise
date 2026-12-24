import SwiftUI

enum AppTab: Hashable { case camera, studio, settings }

/// Discover and Pose Coach join this bar when they are built, so no tab leads to an empty promise.
struct RootView: View {
    @Environment(CameraModel.self) private var camera
    @Environment(PhotoGallery.self) private var gallery
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .camera

    var body: some View {
        TabView(selection: $tab) {
            CameraScreen(openStudio: { tab = .studio })
                .tabItem { Label("Camera", systemImage: "camera.fill") }
                .tag(AppTab.camera)
            StudioScreen(openCamera: { tab = .camera })
                .tabItem { Label("Studio", systemImage: "photo.on.rectangle") }
                .tag(AppTab.studio)
            SettingsScreen()
                .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
                .tag(AppTab.settings)
        }
        .task { await gallery.load() }
        // Runs at launch, and again whenever the tab or app phase changes.
        .task(id: cameraShouldRun) { await camera.setActive(cameraShouldRun) }
    }

    /// The camera stays on through `.inactive`, so glancing at Control Centre doesn't restart it.
    private var cameraShouldRun: Bool { tab == .camera && scenePhase != .background }
}
