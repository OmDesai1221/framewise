import SwiftUI

struct SettingsScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(CameraModel.self) private var camera

    var body: some View {
        @Bindable var settings = settings
        @Bindable var camera = camera
        NavigationStack {
            Form {
                Section {
                    Toggle("Live guidance", isOn: Binding(
                        get: { !camera.isAnalysisPaused },
                        set: { camera.isAnalysisPaused = !$0 }
                    ))
                    Picker("Analysis", selection: $settings.analysisRate) {
                        ForEach(AnalysisRate.allCases) { rate in
                            Text("\(rate.title), \(Int(rate.framesPerSecond)) per second").tag(rate)
                        }
                    }
                    Picker("Feedback pace", selection: $settings.feedbackPace) {
                        ForEach(FeedbackPace.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle("Explain each instruction", isOn: $settings.showsReasons)
                    Toggle("Haptics", isOn: $settings.haptics)
                } header: {
                    Text("Coach")
                } footer: {
                    Text("Analysis slows down by itself if the iPhone gets hot.")
                }

                Section("Overlays") {
                    Toggle("Rule of thirds", isOn: $settings.showsGrid)
                    Toggle("Level", isOn: $settings.showsLevel)
                    Toggle("Subject frame", isOn: $settings.showsSubjectFrame)
                    Toggle("Suggested position", isOn: $settings.showsPlacement)
                }

                Section {
                    Toggle("Also save to Photos", isOn: $settings.copiesToPhotos)
                } header: {
                    Text("Saving")
                } footer: {
                    Text("Photos are kept inside Framewise. Deleting the app deletes them, so turn this on for a second copy.")
                }

                Section("About") {
                    NavigationLink("Privacy") { PrivacyScreen() }
                    NavigationLink("How the coach works") { MethodScreen() }
                    LabeledContent("Version", value: version)
                }
            }
            .navigationTitle("Settings")
        }
        .onChange(of: settings.analysisRate) { camera.analysisChanged() }
        .onChange(of: settings.feedbackPace) { camera.analysisChanged() }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let number = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(number) (\(build))"
    }
}

private struct PrivacyScreen: View {
    var body: some View {
        Form {
            Section("Camera frames") {
                Text("Analysed in memory on this iPhone, then discarded. They are never saved or sent anywhere.")
            }
            Section("Your photos") {
                Text("Stored inside Framewise on this iPhone. They leave only when you share them or save them to Photos.")
            }
            Section("Network") {
                Text("Framewise contains no networking code, accounts, analytics or ads. It works in airplane mode.")
            }
            Section("Permissions") {
                Text("Camera: to show the viewfinder and take photos.")
                Text("Add to Photos: asked for only when you save a copy. Framewise can't see your library.")
            }
        }
        .navigationTitle("Privacy")
    }
}

private struct MethodScreen: View {
    var body: some View {
        Form {
            Section("What it detects") {
                Text("Apple's on-device Vision models find faces, people, cats and dogs. If there are none, they find the most prominent object, without knowing what it is.")
            }
            Section("What it measures") {
                Text("Motion sensors give tilt and camera angle. The detected positions give headroom, size, placement and cropping.")
            }
            Section("How it advises") {
                Text("Fixed rules turn those measurements into one instruction. Lines marked Suggestion are conventions, not facts. Good photos often break them, and advice you ignore goes quiet.")
            }
        }
        .navigationTitle("How the coach works")
    }
}
