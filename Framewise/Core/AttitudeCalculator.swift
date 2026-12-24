import Foundation

/// Converts the gravity vector from Core Motion into roll, elevation and hold orientation.
///
/// Gravity gives the true horizon even when none is visible in the picture, which makes
/// it far more reliable for levelling than searching the image for a horizon line.
enum AttitudeCalculator {
    /// How far past the current orientation the phone must turn before the hold changes.
    /// Above 45 so the hold does not flicker when the phone is held diagonally.
    static let holdSwitchDegrees = 55.0
    /// Minimum share of gravity lying in the screen plane for roll to be trusted.
    static let minimumInPlaneGravity = 0.35

    static func attitude(
        gravityX x: Double,
        gravityY y: Double,
        gravityZ z: Double,
        previousHold: HoldOrientation,
        isFrontCamera: Bool
    ) -> DeviceAttitude {
        let inPlane = (x * x + y * y).squareRoot()
        let reliable = inPlane >= minimumInPlaneGravity
        let screenAngle = atan2(x, -y) * 180 / .pi

        var hold = previousHold
        if reliable, abs(wrapped(screenAngle - previousHold.clockwiseDegrees)) > holdSwitchDegrees {
            hold = nearestHold(to: screenAngle)
        }

        let rearElevation = asin(min(max(z, -1), 1)) * 180 / .pi
        return DeviceAttitude(
            hold: hold,
            rollDegrees: reliable ? wrapped(screenAngle - hold.clockwiseDegrees) : 0,
            elevationDegrees: isFrontCamera ? -rearElevation : rearElevation,
            isRollReliable: reliable
        )
    }

    static func nearestHold(to screenAngle: Double) -> HoldOrientation {
        let all: [HoldOrientation] = [.portrait, .landscapeLeft, .landscapeRight, .portraitUpsideDown]
        return all.min {
            abs(wrapped(screenAngle - $0.clockwiseDegrees)) < abs(wrapped(screenAngle - $1.clockwiseDegrees))
        } ?? .portrait
    }

    /// Wraps an angle to -180...180.
    static func wrapped(_ degrees: Double) -> Double {
        var value = degrees.truncatingRemainder(dividingBy: 360)
        if value > 180 { value -= 360 }
        if value < -180 { value += 360 }
        return value
    }
}
