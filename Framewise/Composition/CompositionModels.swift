import Foundation

enum CompositionIssueKind: String, CaseIterable, Sendable {
    case tilted
    case faceCropped
    case subjectCropped
    case tooLarge
    case tooSmall
    case headroomTight
    case headroomExcessive
    case cameraTooHigh
    case cameraTooLow
    case offsetHorizontally
    case offsetVertically
}

/// What the photographer should do, from their own point of view.
enum GuideDirection: String, Sendable {
    case left, right, up, down
    case closer, back
    case clockwise, counterclockwise
}

/// Keeps facts apart from taste.
enum AdviceBasis: String, Sendable {
    /// Read directly from a sensor or a detection, such as tilt or a cropped face.
    case measured
    /// A compositional convention that good photographs often break.
    case suggestion
}

struct CompositionIssue: Sendable, Equatable {
    var kind: CompositionIssueKind
    var direction: GuideDirection
    /// 0 = barely noticeable, 1 = severe.
    var severity: Double
    /// How sure the app is that the issue is real.
    var confidence: Double
    var basis: AdviceBasis
    /// Tilt in degrees for `.tilted`; otherwise unused.
    var degrees: Double = 0
}

struct CompositionReport: Sendable {
    var issues: [CompositionIssue]
    var subject: CompositionSubject?
    /// Where the subject's focus point is suggested to go, in upright space.
    var suggestedPoint: CGPoint?

    static let empty = CompositionReport(issues: [], subject: nil, suggestedPoint: nil)
}

/// The one thing the photo is treated as being about: a person, a group, an animal or a region.
struct CompositionSubject: Sendable, Equatable {
    var kind: SubjectKind
    var count: Int
    var bounds: CGRect
    var faceBounds: CGRect?
    var hasBody: Bool
    var confidence: Double

    /// The point that placement is judged by: the face when known, otherwise the centre.
    var focus: CGPoint {
        let rect = faceBounds ?? bounds
        return CGPoint(x: rect.midX, y: rect.midY)
    }
}
