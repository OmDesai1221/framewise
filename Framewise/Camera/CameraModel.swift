import AVFoundation
import Observation
import UIKit

enum CameraStatus: Equatable {
    case starting
    case needsPermission
    case running
    case interrupted(String)
    case failed(String)
}

/// Connects camera frames, motion, composition and coaching to the camera screen.
@MainActor
@Observable
final class CameraModel {
    private(set) var status: CameraStatus = .starting
    private(set) var capabilities: CameraCapabilities?
    private(set) var isTorchOn = false
    private(set) var isCapturing = false
    private(set) var isSwitching = false
    /// Goes up at the moment of each exposure, to drive the shutter blink.
    private(set) var exposureCount = 0
    private(set) var heat: HeatLevel = .normal

    private(set) var coachState: CoachState = .searching
    private(set) var report = CompositionReport.empty
    /// The hold that `report` was measured in, needed to draw it over the preview.
    private(set) var reportHold: HoldOrientation = .portrait

    var isAnalysisPaused = false { didSet { analysisChanged() } }
    var errorMessage: String?

    let motion = MotionService()
    var session: AVCaptureSession { camera.session }

    @ObservationIgnored private let camera: CameraManager
    @ObservationIgnored private let processor: FrameProcessor
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let gallery: PhotoGallery
    @ObservationIgnored private var tracker = SubjectTracker()
    @ObservationIgnored private var engine = CompositionEngine()
    @ObservationIgnored private var coach = PhotographyCoach()
    @ObservationIgnored private var position: CameraPosition = .rear
    @ObservationIgnored private var isActive = false

    init(settings: AppSettings, gallery: PhotoGallery) {
        self.settings = settings
        self.gallery = gallery
        let processor = FrameProcessor()
        self.processor = processor
        camera = CameraManager(frameProcessor: processor)

        camera.onEvent = { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) }
        }
        processor.onResult = { [weak self] frame in
            Task { @MainActor in self?.handle(frame) }
        }
        motion.onHoldChange = { [weak self] hold in
            self?.processor.update { $0.hold = hold }
            self?.resetGuidance()
        }
        _ = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.readHeat() }
        }
    }

    // MARK: Lifecycle

    /// Call whenever the camera screen becomes visible or hidden, or the app changes phase.
    func setActive(_ active: Bool) async {
        isActive = active
        guard active else {
            camera.stop()
            motion.stop()
            resetGuidance()
            UIApplication.shared.isIdleTimerDisabled = false
            return
        }
        guard await isPermitted() else {
            status = .needsPermission
            return
        }
        // The person may have left the screen while the permission question was open.
        guard isActive else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        readHeat()
        motion.start()
        camera.start(position: position)
    }

    private func isPermitted() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
    }

    // MARK: Controls

    func retry() {
        status = .starting
        camera.start(position: position)
    }

    func toggleTorch() { camera.setTorch(!isTorchOn) }

    func select(_ lens: LensOption) {
        camera.select(lens)
        resetGuidance()
    }

    func switchCamera() {
        guard status == .running, !isSwitching, !isCapturing else { return }
        isSwitching = true
        position = position == .rear ? .front : .rear
        camera.use(position)
    }

    func capture() async {
        guard status == .running, !isCapturing, !isSwitching else { return }
        isCapturing = true
        defer { isCapturing = false }
        let note = coachNote
        do {
            let image = try await camera.capturePhoto { [weak self] in
                MainActor.assumeIsolated { self?.exposureCount += 1 }
            }
            let photo = try await gallery.add(image, lens: capabilities?.selectedLens?.label,
                                              usedFrontCamera: position == .front, coachNote: note)
            if settings.copiesToPhotos { try await PhotoLibraryExporter.add(gallery.url(for: photo)) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Call when a setting that affects analysis has changed.
    func analysisChanged() {
        coach.pace = settings.feedbackPace
        let interval = isAnalysisPaused ? nil : AnalysisRatePolicy.interval(for: settings.analysisRate, heat: heat)
        processor.update { $0.interval = interval }
        if interval == nil { resetGuidance() }
    }

    // MARK: Incoming

    private func handle(_ event: CameraEvent) {
        switch event {
        case .running(let new):
            if capabilities?.position != new.position { resetGuidance() }
            capabilities = new
            position = new.position
            motion.isFrontCamera = new.position == .front
            let isFront = new.position == .front
            processor.update { $0.isFrontCamera = isFront }
            isSwitching = false
            status = .running
        case .interrupted(let message):
            isSwitching = false
            isTorchOn = false
            status = .interrupted(message)
            resetGuidance()
        case .failed(let message):
            isSwitching = false
            status = .failed(message)
            resetGuidance()
        case .torchChanged(let on):
            isTorchOn = on
        }
    }

    private func handle(_ frame: AnalysedFrame) {
        let attitude = motion.attitude
        // Ignore results that were already on their way when something changed.
        guard isActive, status == .running, !isAnalysisPaused, !isSwitching, frame.hold == attitude.hold,
              frame.isFrontCamera == (position == .front) else { return }

        let subjects = tracker.update(frame.subjects, time: frame.time)
        let observation = FrameObservation(time: frame.time, subjects: subjects, attitude: attitude,
                                           isFrontCamera: frame.isFrontCamera)
        report = engine.evaluate(observation, active: coach.activeKind)
        reportHold = frame.hold
        let next = coach.update(report, time: frame.time, isFrontCamera: frame.isFrontCamera)
        if next != coachState { coachState = next }
    }

    private func readHeat() {
        switch ProcessInfo.processInfo.thermalState {
        case .serious: heat = .serious
        case .critical: heat = .critical
        default: heat = .normal
        }
        analysisChanged()
    }

    private func resetGuidance() {
        tracker.reset()
        engine.reset()
        coach.reset()
        report = .empty
        coachState = .searching
    }

    private var coachNote: String? {
        switch coachState {
        case .advice(let instruction): return instruction.headline
        case .goodFraming: return "Good framing"
        case .searching, .observing: return nil
        }
    }
}
