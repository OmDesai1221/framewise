import Foundation

/// Smooths detections between analysed frames, so boxes and advice do not jitter,
/// and briefly holds a subject that a single frame missed.
struct SubjectTracker {
    private struct Track {
        var subject: DetectedSubject
        var lastSeen: TimeInterval
    }

    /// Seconds a subject survives without being detected.
    var holdTime: TimeInterval = 0.45
    /// Time constant for smoothing. Smaller follows movement faster.
    var smoothing: TimeInterval = 0.18

    private var tracks: [Track] = []
    private var lastUpdate: TimeInterval?

    mutating func reset() {
        tracks = []
        lastUpdate = nil
    }

    mutating func update(_ detections: [DetectedSubject], time: TimeInterval) -> [DetectedSubject] {
        let elapsed = max(0, time - (lastUpdate ?? time))
        lastUpdate = time
        let weight = elapsed > 0 ? 1 - exp(-elapsed / smoothing) : 1

        var remaining = tracks
        var next: [Track] = []
        for detection in detections {
            let match = remaining.indices
                .filter { remaining[$0].subject.kind == detection.kind }
                .map { (index: $0, overlap: FrameGeometry.intersectionOverUnion(remaining[$0].subject.bounds, detection.bounds)) }
                .filter { $0.overlap > 0.2 }
                .max { $0.overlap < $1.overlap }
            if let match {
                let previous = remaining.remove(at: match.index).subject
                next.append(Track(subject: Self.blend(previous, detection, weight: weight), lastSeen: time))
            } else {
                next.append(Track(subject: detection, lastSeen: time))
            }
        }

        // Keep recently lost tracks, unless the detector now sees a real subject
        // and the lost one was only a prominent region.
        let seesRealSubject = detections.contains { $0.kind != .salientRegion }
        next += remaining.filter {
            time - $0.lastSeen <= holdTime && !(seesRealSubject && $0.subject.kind == .salientRegion)
        }
        tracks = next
        return next.map(\.subject)
    }

    private static func blend(_ old: DetectedSubject, _ new: DetectedSubject, weight: Double) -> DetectedSubject {
        // A body appearing or disappearing changes what `bounds` means, so do not mix them.
        guard old.hasBody == new.hasBody else { return new }
        var result = new
        result.bounds = mix(old.bounds, new.bounds, weight)
        if let oldFace = old.faceBounds, let newFace = new.faceBounds {
            result.faceBounds = mix(oldFace, newFace, weight)
        }
        result.confidence = old.confidence + (new.confidence - old.confidence) * weight
        return result
    }

    private static func mix(_ a: CGRect, _ b: CGRect, _ weight: Double) -> CGRect {
        func lerp(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * CGFloat(weight) }
        return CGRect(x: lerp(a.minX, b.minX), y: lerp(a.minY, b.minY),
                      width: lerp(a.width, b.width), height: lerp(a.height, b.height))
    }
}
