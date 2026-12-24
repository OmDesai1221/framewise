import Foundation
@testable import Framewise

func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }

/// A standing person whose face is centred at the top of the body.
func person(centreX: Double, top: Double, height: Double, width: Double = 0.25, confidence: Double = 0.95) -> DetectedSubject {
    let face = height * 0.16
    return DetectedSubject(
        kind: .person, bounds: rect(centreX - width / 2, top, width, height),
        faceBounds: rect(centreX - face * 0.4, top + face * 0.3, face * 0.8, face),
        hasBody: true, confidence: confidence
    )
}

func region(_ bounds: CGRect, confidence: Double = 0.9) -> DetectedSubject {
    DetectedSubject(kind: .salientRegion, bounds: bounds, faceBounds: nil, hasBody: true, confidence: confidence)
}

func frame(_ subjects: [DetectedSubject], roll: Double = 0, elevation: Double = 0,
           front: Bool = false, time: TimeInterval = 0) -> FrameObservation {
    FrameObservation(
        time: time, subjects: subjects,
        attitude: DeviceAttitude(hold: .portrait, rollDegrees: roll, elevationDegrees: elevation, isRollReliable: true),
        isFrontCamera: front
    )
}

func issues(_ frame: FrameObservation, active: CompositionIssueKind? = nil) -> [CompositionIssue] {
    var engine = CompositionEngine()
    return engine.evaluate(frame, active: active).issues
}
