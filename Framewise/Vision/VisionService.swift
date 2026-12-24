import CoreVideo
import ImageIO
import Vision

/// Runs Apple's built-in Vision detectors on the device. Nothing is downloaded or uploaded.
/// Used from a single queue; the request objects are reused between frames.
final class VisionService {
    private let faces = VNDetectFaceRectanglesRequest()
    private let bodies: VNDetectHumanRectanglesRequest = {
        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = false
        return request
    }()
    private let animals = VNRecognizeAnimalsRequest()
    private let prominence = VNGenerateObjectnessBasedSaliencyImageRequest()

    /// - Parameter pixels: a frame that already matches the portrait preview.
    /// - Returns: subjects in upright, top-left-origin coordinates.
    func subjects(in pixels: CVPixelBuffer, hold: HoldOrientation) -> [DetectedSubject] {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: Self.imageOrientation(for: hold), options: [:])
        do {
            try handler.perform([faces, bodies, animals])
        } catch {
            return []
        }

        let people = SubjectAssembler.people(
            faces: (faces.results ?? []).map(Self.box),
            bodies: (bodies.results ?? []).map(Self.box)
        )
        let creatures = (animals.results ?? []).filter { $0.confidence >= 0.5 }.map {
            DetectedSubject(kind: .animal, bounds: FrameGeometry.fromVision($0.boundingBox),
                            faceBounds: nil, hasBody: true, confidence: Double($0.confidence))
        }
        guard people.isEmpty, creatures.isEmpty else { return people + creatures }

        // Only look for a prominent object when there is no person or animal, to save power.
        return prominentRegion(using: handler).map { [$0] } ?? []
    }

    private func prominentRegion(using handler: VNImageRequestHandler) -> DetectedSubject? {
        guard (try? handler.perform([prominence])) != nil,
              let objects = prominence.results?.first?.salientObjects else { return nil }
        return objects
            .map { DetectedSubject(kind: .salientRegion, bounds: FrameGeometry.fromVision($0.boundingBox),
                                   faceBounds: nil, hasBody: true, confidence: Double($0.confidence)) }
            // A region covering nearly everything says nothing about where the subject is.
            .filter { (0.01...0.6).contains(Double($0.bounds.width * $0.bounds.height)) && $0.confidence >= 0.5 }
            .max { $0.confidence < $1.confidence }
    }

    private static func box(_ observation: VNDetectedObjectObservation) -> SubjectAssembler.Box {
        SubjectAssembler.Box(rect: FrameGeometry.fromVision(observation.boundingBox), confidence: Double(observation.confidence))
    }

    /// Tells Vision which edge of the portrait frame is really up, because its detectors
    /// expect people the right way round.
    private static func imageOrientation(for hold: HoldOrientation) -> CGImagePropertyOrientation {
        switch hold {
        case .portrait: return .up
        case .landscapeLeft: return .left
        case .landscapeRight: return .right
        case .portraitUpsideDown: return .down
        }
    }
}
