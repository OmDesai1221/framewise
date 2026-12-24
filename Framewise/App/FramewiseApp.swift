import SwiftUI

@main
struct FramewiseApp: App {
    @State private var settings: AppSettings
    @State private var gallery: PhotoGallery
    @State private var camera: CameraModel

    init() {
        let settings = AppSettings()
        let gallery = PhotoGallery(store: .inApplicationSupport())
        _settings = State(initialValue: settings)
        _gallery = State(initialValue: gallery)
        _camera = State(initialValue: CameraModel(settings: settings, gallery: gallery))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(gallery)
                .environment(camera)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
