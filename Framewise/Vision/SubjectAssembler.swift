import Foundation

/// Joins separate face and body detections into people.
enum SubjectAssembler {
    struct Box: Sendable, Equatable {
        var rect: CGRect
        var confidence: Double
    }

    static let minimumConfidence = 0.45

    static func people(faces: [Box], bodies: [Box]) -> [DetectedSubject] {
        var unmatchedFaces = faces.filter { $0.confidence >= minimumConfidence }
        var people: [DetectedSubject] = []

        for body in bodies where body.confidence >= minimumConfidence {
            let match = unmatchedFaces.indices
                .filter { belongs(face: unmatchedFaces[$0].rect, to: body.rect) }
                .max { area(unmatchedFaces[$0].rect) < area(unmatchedFaces[$1].rect) }
            let face = match.map { unmatchedFaces.remove(at: $0) }
            people.append(DetectedSubject(
                kind: .person,
                bounds: face.map { body.rect.union($0.rect) } ?? body.rect,
                faceBounds: face?.rect,
                hasBody: true,
                confidence: max(body.confidence, face?.confidence ?? 0)
            ))
        }

        for face in unmatchedFaces {
            people.append(DetectedSubject(
                kind: .person, bounds: face.rect, faceBounds: face.rect,
                hasBody: false, confidence: face.confidence
            ))
        }
        return people
    }

    /// A face belongs to a body when its centre sits in the body's upper half.
    private static func belongs(face: CGRect, to body: CGRect) -> Bool {
        face.midX >= body.minX && face.midX <= body.maxX
            && face.midY >= body.minY - face.height * 0.5
            && face.midY <= body.minY + body.height * 0.5
    }

    private static func area(_ rect: CGRect) -> Double { Double(rect.width * rect.height) }
}
