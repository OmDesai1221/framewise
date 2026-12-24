import AVFoundation

enum CameraPosition: Sendable { case rear, front }

struct LensOption: Sendable, Equatable, Identifiable {
    /// For example "0.5×".
    let label: String
    let zoomFactor: CGFloat
    var id: String { label }
}

/// What the currently active camera can actually do. The interface only offers these.
struct CameraCapabilities: Sendable, Equatable {
    var position: CameraPosition
    var hasTorch: Bool
    var lenses: [LensOption]
    var selectedLens: LensOption?
}

enum CameraEvent: Sendable {
    case running(CameraCapabilities)
    case interrupted(String)
    case failed(String)
    case torchChanged(Bool)
}

struct CapturedImage: Sendable {
    let data: Data
    let fileExtension: String
}

enum CameraError: LocalizedError {
    case notReady
    case noImageData

    var errorDescription: String? {
        switch self {
        case .notReady: return "The camera isn't ready yet. Try again in a moment."
        case .noImageData: return "The camera didn't return a photo. Try again."
        }
    }
}

/// Owns the capture session. All session work happens on `sessionQueue`, never on the main thread.
/// Mutable state is confined to that queue, which is why `@unchecked Sendable` is safe here.
final class CameraManager: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()

    /// Always called on the main queue.
    var onEvent: ((CameraEvent) -> Void)?

    private let sessionQueue = DispatchQueue(label: "framewise.camera.session")
    private let videoQueue = DispatchQueue(label: "framewise.camera.frames", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let frameProcessor: FrameProcessor

    private var input: AVCaptureDeviceInput?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var pendingCaptures: [Int64: PhotoCaptureHandler] = [:]
    private var isConfigured = false
    private var wantsToRun = false
    private var selectedLens: LensOption?

    init(frameProcessor: FrameProcessor) {
        self.frameProcessor = frameProcessor
        super.init()
        observeSession()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    // MARK: Lifecycle

    func start(position: CameraPosition) {
        sessionQueue.async { [self] in
            wantsToRun = true
            do {
                if !isConfigured { try configure(position: position) }
                if !session.isRunning { session.startRunning() }
                if session.isRunning { announceRunning() }
            } catch {
                send(.failed(error.localizedDescription))
            }
        }
    }

    func stop() {
        sessionQueue.async { [self] in
            wantsToRun = false
            if session.isRunning { session.stopRunning() }
            send(.torchChanged(false))
        }
    }

    func use(_ position: CameraPosition) {
        sessionQueue.async { [self] in
            guard isConfigured else { return }
            do {
                try configure(position: position)
                send(.torchChanged(false))
                announceRunning()
            } catch {
                send(.failed(error.localizedDescription))
            }
        }
    }

    // MARK: Controls

    func setTorch(_ on: Bool) {
        sessionQueue.async { [self] in
            guard let device = input?.device, device.hasTorch, device.isTorchAvailable else {
                send(.torchChanged(false))
                return
            }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if on { try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel) } else { device.torchMode = .off }
                send(.torchChanged(on))
            } catch {
                send(.torchChanged(device.torchMode == .on))
            }
        }
    }

    func select(_ lens: LensOption) {
        sessionQueue.async { [self] in
            guard let device = input?.device else { return }
            do {
                try device.lockForConfiguration()
                device.ramp(toVideoZoomFactor: clamped(lens.zoomFactor, for: device), withRate: 12)
                device.unlockForConfiguration()
                selectedLens = lens
                announceRunning()
            } catch {
                // Another process holds the camera configuration. The current lens stays selected.
                announceRunning()
            }
        }
    }

    /// - Parameter willCapture: called on the main queue at the moment of exposure.
    func capturePhoto(willCapture: @escaping @Sendable () -> Void) async throws -> CapturedImage {
        try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async { [self] in
                guard session.isRunning, let connection = photoOutput.connection(with: .video), connection.isActive else {
                    continuation.resume(throwing: CameraError.notReady)
                    return
                }
                if let angle = rotationCoordinator?.videoRotationAngleForHorizonLevelCapture,
                   connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }

                let usesHEVC = photoOutput.availablePhotoCodecTypes.contains(.hevc)
                let settings = usesHEVC
                    ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
                    : AVCapturePhotoSettings()
                settings.maxPhotoDimensions = photoOutput.maxPhotoDimensions
                settings.photoQualityPrioritization = .balanced

                let id = settings.uniqueID
                let handler = PhotoCaptureHandler(willCapture: willCapture) { [weak self] result in
                    if let self { sessionQueue.async { self.pendingCaptures[id] = nil } }
                    continuation.resume(with: result.map {
                        CapturedImage(data: $0, fileExtension: usesHEVC ? "heic" : "jpg")
                    })
                }
                // The output keeps only a weak reference to its delegate.
                pendingCaptures[id] = handler
                photoOutput.capturePhoto(with: settings, delegate: handler)
            }
        }
    }

    // MARK: Configuration

    private enum SetupError: LocalizedError {
        case noCamera, cannotAddInput, cannotAddOutput

        var errorDescription: String? {
            switch self {
            case .noCamera: return "No camera was found. The iOS Simulator has none, so run Framewise on an iPhone."
            case .cannotAddInput: return "The camera is in use or unavailable."
            case .cannotAddOutput: return "This device's camera doesn't support what Framewise needs."
            }
        }
    }

    private func configure(position: CameraPosition) throws {
        guard let device = Self.bestDevice(for: position) else { throw SetupError.noCamera }
        try install(AVCaptureDeviceInput(device: device))
        // The session settles on a capture format when `install` commits, so anything that
        // depends on the format has to come after it.
        try prepare(device, position: position)
        isConfigured = true
    }

    private func install(_ newInput: AVCaptureDeviceInput) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }

        let previous = input
        if let previous { session.removeInput(previous) }
        guard session.canAddInput(newInput) else {
            if let previous, session.canAddInput(previous) { session.addInput(previous) }
            throw SetupError.cannotAddInput
        }
        session.addInput(newInput)
        input = newInput

        if !isConfigured { try addOutputs() }
    }

    private func prepare(_ device: AVCaptureDevice, position: CameraPosition) throws {
        // Setting dimensions the new camera cannot produce raises an exception, so pick from its own list.
        if let largest = device.activeFormat.supportedMaxPhotoDimensions
            .max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }) {
            photoOutput.maxPhotoDimensions = largest
        }

        // Analysis frames are turned and mirrored to match the preview exactly, so a point
        // found by Vision is the same point the photographer sees.
        if let connection = videoOutput.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = position == .front
            }
        }

        rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        selectedLens = Self.lenses(for: device).first { $0.label == "1×" }
        if let selectedLens {
            try device.lockForConfiguration()
            device.videoZoomFactor = clamped(selectedLens.zoomFactor, for: device)
            device.unlockForConfiguration()
        }
    }

    private func addOutputs() throws {
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(frameProcessor, queue: videoQueue)
        guard session.outputs.isEmpty else { return }
        guard session.canAddOutput(photoOutput), session.canAddOutput(videoOutput) else { throw SetupError.cannotAddOutput }
        session.addOutput(photoOutput)
        session.addOutput(videoOutput)
        // Preview-sized frames are ample for detection and far cheaper than full-resolution ones.
        videoOutput.automaticallyConfiguresOutputBufferDimensions = false
        videoOutput.deliversPreviewSizedOutputBuffers = true
    }

    private static func bestDevice(for position: CameraPosition) -> AVCaptureDevice? {
        switch position {
        case .front:
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        case .rear:
            // The combined "virtual" camera switches between physical lenses smoothly.
            // The iPhone 12 Pro exposes the triple camera; the others are fallbacks.
            let types: [AVCaptureDevice.DeviceType] = [
                .builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera
            ]
            return types.lazy.compactMap { AVCaptureDevice.default($0, for: .video, position: .back) }.first
        }
    }

    /// Reads the physical lenses from the device instead of assuming 0.5×, 1× and 2×.
    private static func lenses(for device: AVCaptureDevice) -> [LensOption] {
        guard device.isVirtualDevice else { return [LensOption(label: "1×", zoomFactor: 1)] }
        let factors = [CGFloat(1)] + device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat($0.doubleValue) }
        let wideIndex = device.constituentDevices.firstIndex { $0.deviceType == .builtInWideAngleCamera } ?? 0
        let wide = factors.indices.contains(wideIndex) ? factors[wideIndex] : 1
        return factors.map { factor in
            let value = Double(factor / wide)
            let text = value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
            return LensOption(label: "\(text)×", zoomFactor: factor)
        }
    }

    private func clamped(_ factor: CGFloat, for device: AVCaptureDevice) -> CGFloat {
        min(max(factor, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
    }

    // MARK: Events

    private func announceRunning() {
        guard let device = input?.device else { return }
        send(.running(CameraCapabilities(
            position: device.position == .front ? .front : .rear,
            hasTorch: device.hasTorch,
            lenses: Self.lenses(for: device),
            selectedLens: selectedLens
        )))
    }

    private func send(_ event: CameraEvent) {
        DispatchQueue.main.async { [weak self] in self?.onEvent?(event) }
    }

    private func observeSession() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(wasInterrupted(_:)),
                           name: AVCaptureSession.wasInterruptedNotification, object: session)
        center.addObserver(self, selector: #selector(interruptionEnded(_:)),
                           name: AVCaptureSession.interruptionEndedNotification, object: session)
        center.addObserver(self, selector: #selector(runtimeError(_:)),
                           name: AVCaptureSession.runtimeErrorNotification, object: session)
    }

    @objc private func wasInterrupted(_ notification: Notification) {
        let raw = notification.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int
        let message: String
        switch raw.flatMap({ AVCaptureSession.InterruptionReason(rawValue: $0) }) {
        case .videoDeviceInUseByAnotherClient: message = "Another app is using the camera."
        case .videoDeviceNotAvailableWithMultipleForegroundApps: message = "The camera is unavailable while apps share the screen."
        case .videoDeviceNotAvailableDueToSystemPressure: message = "The iPhone is too hot. The camera will return when it cools."
        default: message = "The camera is paused."
        }
        send(.interrupted(message))
    }

    @objc private func interruptionEnded(_ notification: Notification) {
        sessionQueue.async { [self] in
            guard wantsToRun else { return }
            if !session.isRunning { session.startRunning() }
            if session.isRunning { announceRunning() }
        }
    }

    @objc private func runtimeError(_ notification: Notification) {
        let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError
        sessionQueue.async { [self] in
            // iOS restarted its media services; the session can simply be started again.
            if error?.code == .mediaServicesWereReset, wantsToRun {
                session.startRunning()
                if session.isRunning { announceRunning(); return }
            }
            send(.failed(error?.localizedDescription ?? "The camera stopped unexpectedly."))
        }
    }
}
