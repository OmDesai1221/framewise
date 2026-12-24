import CoreMotion
import Observation

/// Publishes how the phone is held and tilted.
@MainActor
@Observable
final class MotionService {
    /// Changes about 30 times a second. Only small views, such as the level, should read it.
    private(set) var attitude = DeviceAttitude.level
    /// Changes only when the phone is turned, so larger views can read it cheaply.
    private(set) var hold: HoldOrientation = .portrait

    @ObservationIgnored var isFrontCamera = false
    @ObservationIgnored var onHoldChange: ((HoldOrientation) -> Void)?
    @ObservationIgnored private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let gravity = motion?.gravity else { return }
            // Delivered on the main queue, as requested above.
            MainActor.assumeIsolated { self?.receive(gravity) }
        }
    }

    func stop() { manager.stopDeviceMotionUpdates() }

    private func receive(_ gravity: CMAcceleration) {
        attitude = AttitudeCalculator.attitude(
            gravityX: gravity.x, gravityY: gravity.y, gravityZ: gravity.z,
            previousHold: hold, isFrontCamera: isFrontCamera
        )
        guard attitude.hold != hold else { return }
        hold = attitude.hold
        onHoldChange?(hold)
    }
}
