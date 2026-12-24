import SwiftUI

struct CameraScreen: View {
    let openStudio: () -> Void

    @Environment(CameraModel.self) private var camera
    @Environment(AppSettings.self) private var settings
    @Environment(PhotoGallery.self) private var gallery
    @State private var isBlinking = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if camera.status == .needsPermission {
                CameraPermissionView()
            } else {
                VStack(spacing: 0) {
                    topBar
                    viewfinder
                    banner
                        .padding(.horizontal, 18)
                        .frame(height: 56)
                        .opacity(hold.isLandscape ? 0 : 1)
                        .accessibilityHidden(hold.isLandscape)
                    shutterRow
                }
            }
        }
        .alert("Photo problem", isPresented: Binding(
            get: { camera.errorMessage != nil },
            set: { if !$0 { camera.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(camera.errorMessage ?? "")
        }
        .onChange(of: camera.exposureCount) { blink() }
        .sensoryFeedback(.impact(weight: .medium), trigger: camera.exposureCount) { _, _ in settings.haptics }
        .sensoryFeedback(.success, trigger: camera.coachState) { _, new in settings.haptics && new == .goodFraming }
    }

    private var hold: HoldOrientation { camera.motion.hold }

    /// Turns icons to stay upright while the interface itself stays in portrait.
    private var iconAngle: Angle { .degrees(-hold.clockwiseDegrees) }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 4) {
            if camera.capabilities?.hasTorch == true {
                Button { camera.toggleTorch() } label: {
                    icon(camera.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill",
                         color: camera.isTorchOn ? Theme.accent : Theme.text)
                }
                .disabled(camera.status != .running)
                .accessibilityLabel("Torch")
                .accessibilityValue(camera.isTorchOn ? "On" : "Off")
            }
            Spacer()
            Text(detectionStatus)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
            Spacer()
            overlayMenu
            Button { camera.isAnalysisPaused.toggle() } label: {
                icon(camera.isAnalysisPaused ? "play.fill" : "pause.fill",
                     color: camera.isAnalysisPaused ? Theme.accent : Theme.text)
            }
            .accessibilityLabel(camera.isAnalysisPaused ? "Resume guidance" : "Pause guidance")
        }
        .padding(.horizontal, 8)
        .frame(height: 44)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var overlayMenu: some View {
        @Bindable var settings = settings
        return Menu {
            Toggle("Rule of thirds", isOn: $settings.showsGrid)
            Toggle("Level", isOn: $settings.showsLevel)
            Toggle("Subject frame", isOn: $settings.showsSubjectFrame)
            Toggle("Suggested position", isOn: $settings.showsPlacement)
        } label: {
            icon("squareshape.split.3x3", color: Theme.text)
        }
        .accessibilityLabel("Overlays")
    }

    private func icon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(color)
            .rotationEffect(iconAngle)
            .animation(.easeInOut(duration: 0.25), value: hold)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    /// Only what was really detected. A prominent region is never given a name.
    private var detectionStatus: String {
        guard camera.status == .running, !camera.isAnalysisPaused, let subject = camera.report.subject else { return "" }
        switch subject.kind {
        case .person: return subject.count == 1 ? "1 person" : "\(subject.count) people"
        case .animal: return "Cat or dog"
        case .salientRegion: return "Object in focus area"
        }
    }

    // MARK: Viewfinder

    private var viewfinder: some View {
        ZStack {
            CameraPreview(session: camera.session)
            if camera.status == .running {
                if settings.showsGrid { ThirdsGrid() }
                SubjectOverlay(report: camera.report, hold: camera.reportHold,
                               showsFrame: settings.showsSubjectFrame, showsPlacement: settings.showsPlacement)
                if settings.showsLevel { LevelIndicator(motion: camera.motion) }
                if hold.isLandscape { landscapeBanner }
                lensPicker
            } else {
                statusMessage
            }
            Color.black
                .opacity(isBlinking || camera.isSwitching ? 1 : 0)
                .allowsHitTesting(false)
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .clipped()
        .layoutPriority(1)
    }

    /// Held sideways, the instruction moves along the photo's lower edge and turns to stay readable.
    private var landscapeBanner: some View {
        GeometryReader { proxy in
            banner
                .padding(.horizontal, 14)
                .frame(width: proxy.size.height * 0.72, height: 56)
                .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 14))
                .rotationEffect(iconAngle)
                .position(x: hold == .landscapeLeft ? 40 : proxy.size.width - 40, y: proxy.size.height / 2)
        }
        .allowsHitTesting(false)
    }

    private var banner: some View {
        CoachBanner(state: camera.coachState, isPaused: camera.isAnalysisPaused,
                    isCoolingDown: camera.heat == .critical, showsReason: settings.showsReasons)
    }

    @ViewBuilder
    private var lensPicker: some View {
        if let capabilities = camera.capabilities, capabilities.lenses.count > 1 {
            HStack(spacing: 2) {
                ForEach(capabilities.lenses) { lens in
                    let isSelected = lens == capabilities.selectedLens
                    Button { camera.select(lens) } label: {
                        Text(lens.label)
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(isSelected ? Theme.accent : Theme.text)
                            .rotationEffect(iconAngle)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("\(lens.label) lens")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .background(.black.opacity(0.45), in: Capsule())
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 10)
        }
    }

    @ViewBuilder
    private var statusMessage: some View {
        switch camera.status {
        case .interrupted(let message):
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.text)
                .padding(32)
        case .failed(let message):
            VStack(spacing: 16) {
                Text(message).multilineTextAlignment(.center).foregroundStyle(Theme.text)
                Button("Try again") { camera.retry() }.buttonStyle(.bordered)
            }
            .padding(32)
        case .starting, .running, .needsPermission:
            EmptyView()
        }
    }

    // MARK: Shutter row

    private var shutterRow: some View {
        HStack {
            Button(action: openStudio) {
                Group {
                    if let latest = gallery.photos.first {
                        PhotoThumbnail(url: gallery.url(for: latest))
                    } else {
                        Theme.surface.overlay {
                            Image(systemName: "photo").foregroundStyle(Theme.secondaryText)
                        }
                    }
                }
                .frame(width: 50, height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .rotationEffect(iconAngle)
            }
            .accessibilityLabel(gallery.photos.isEmpty ? "Studio, no photos yet" : "Open last photo in Studio")
            Spacer()
            Button { Task { await camera.capture() } } label: {
                ZStack {
                    Circle().strokeBorder(ringColor, lineWidth: 3)
                    Circle().fill(Theme.text).padding(6)
                }
                .frame(width: 72, height: 72)
                .opacity(camera.isCapturing ? 0.5 : 1)
                .animation(.easeOut(duration: 0.2), value: camera.coachState)
            }
            .disabled(camera.status != .running)
            .accessibilityLabel("Take photo")
            Spacer()
            Button { camera.switchCamera() } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .rotationEffect(iconAngle)
                    .frame(width: 50, height: 50)
                    .background(Theme.surface, in: Circle())
            }
            .disabled(camera.status != .running)
            .accessibilityLabel(camera.capabilities?.position == .front ? "Use rear camera" : "Use front camera")
        }
        .padding(.horizontal, 32)
        .frame(height: 84)
    }

    /// The ring turns green with good framing, so the cue is right under the thumb.
    private var ringColor: Color { camera.coachState == .goodFraming ? Theme.good : Theme.text }

    private func blink() {
        isBlinking = true
        Task {
            try? await Task.sleep(for: .milliseconds(70))
            withAnimation(.easeOut(duration: 0.12)) { isBlinking = false }
        }
    }
}

private struct CameraPermissionView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "camera")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text("Framewise needs the camera")
                .font(.title2.weight(.semibold))
                .fontWidth(.expanded)
                .multilineTextAlignment(.center)
            Text("Frames are analysed on this iPhone and then discarded. Only the photos you take are kept.")
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(.black)
        }
        .padding(32)
    }
}
