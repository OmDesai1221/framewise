import Foundation

/// Coordinate conversions between Vision, "upright" space and the portrait preview.
/// The interface is locked to portrait, so the preview never rotates; only the hold does.
enum FrameGeometry {
    /// Vision uses a bottom-left origin. Everything else in the app uses top-left.
    static func fromVision(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: 1 - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Maps a point in upright space onto the portrait preview.
    static func uprightToPreview(_ point: CGPoint, hold: HoldOrientation) -> CGPoint {
        switch hold {
        case .portrait: return point
        case .landscapeLeft: return CGPoint(x: 1 - point.y, y: point.x)
        case .landscapeRight: return CGPoint(x: point.y, y: 1 - point.x)
        case .portraitUpsideDown: return CGPoint(x: 1 - point.x, y: 1 - point.y)
        }
    }

    static func uprightToPreview(_ rect: CGRect, hold: HoldOrientation) -> CGRect {
        let a = uprightToPreview(CGPoint(x: rect.minX, y: rect.minY), hold: hold)
        let b = uprightToPreview(CGPoint(x: rect.maxX, y: rect.maxY), hold: hold)
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    static func intersectionOverUnion(_ a: CGRect, _ b: CGRect) -> Double {
        let overlap = a.intersection(b)
        guard !overlap.isNull, !overlap.isEmpty else { return 0 }
        let shared = Double(overlap.width * overlap.height)
        let total = Double(a.width * a.height + b.width * b.height) - shared
        return total > 0 ? shared / total : 0
    }
}
