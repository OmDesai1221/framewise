import Foundation

// All rectangles in these models are normalised (0...1) with a TOP-LEFT origin,
// in "upright" space: the image as a person would see it with the world the right
// way up, however the phone is being held.

enum SubjectKind: String, Sendable, Equatable {
    case person
    case animal
    /// A region Vision considers visually prominent. It is not an identified object.
    case salientRegion
}

struct DetectedSubject: Sendable, Equatable {
    var kind: SubjectKind
    var bounds: CGRect
    /// Present only for people whose face was detected.
    var faceBounds: CGRect?
    /// False when only a face was found and `bounds` is therefore just the face.
    var hasBody: Bool
    /// The detector's own confidence, 0...1.
    var confidence: Double
}

/// How the phone is physically held. The names match `UIDeviceOrientation`.
enum HoldOrientation: Sendable, Equatable {
    case portrait
    /// Top edge of the phone points left.
    case landscapeLeft
    /// Top edge of the phone points right.
    case landscapeRight
    case portraitUpsideDown

    var isLandscape: Bool { self == .landscapeLeft || self == .landscapeRight }

    /// Clockwise rotation of the phone from upright portrait, in degrees.
    var clockwiseDegrees: Double {
        switch self {
        case .portrait: return 0
        case .landscapeRight: return 90
        case .portraitUpsideDown: return 180
        case .landscapeLeft: return -90
        }
    }
}

struct DeviceAttitude: Sendable, Equatable {
    var hold: HoldOrientation
    /// Degrees away from level for the current hold. Positive = phone turned clockwise.
    var rollDegrees: Double
    /// Degrees the active camera points above (+) or below (-) the horizon.
    var elevationDegrees: Double
    /// Roll has no useful meaning when the phone is nearly flat.
    var isRollReliable: Bool

    static let level = DeviceAttitude(hold: .portrait, rollDegrees: 0, elevationDegrees: 0, isRollReliable: true)
}

struct FrameObservation: Sendable {
    /// Seconds on a monotonic clock.
    var time: TimeInterval
    var subjects: [DetectedSubject]
    var attitude: DeviceAttitude
    var isFrontCamera: Bool
}
