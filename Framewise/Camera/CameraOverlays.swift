import SwiftUI

struct ThirdsGrid: View {
    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let size = proxy.size
                for third in [CGFloat(1) / 3, CGFloat(2) / 3] {
                    path.move(to: CGPoint(x: size.width * third, y: 0))
                    path.addLine(to: CGPoint(x: size.width * third, y: size.height))
                    path.move(to: CGPoint(x: 0, y: size.height * third))
                    path.addLine(to: CGPoint(x: size.width, y: size.height * third))
                }
            }
            .stroke(Color.white.opacity(0.28), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A short line that stays parallel to the real horizon, measured by the motion sensors.
struct LevelIndicator: View {
    let motion: MotionService

    var body: some View {
        let attitude = motion.attitude
        let isLevel = abs(attitude.rollDegrees) < 1
        ZStack {
            // Fixed marks, aligned with the phone.
            HStack(spacing: 96) {
                Capsule().frame(width: 14, height: 1.5)
                Capsule().frame(width: 14, height: 1.5)
            }
            .foregroundStyle(Color.white.opacity(0.7))
            .rotationEffect(.degrees(-attitude.hold.clockwiseDegrees))
            // The horizon.
            Capsule()
                .fill(isLevel ? Theme.good : Theme.accent)
                .frame(width: 84, height: 2)
                .rotationEffect(.degrees(-(attitude.hold.clockwiseDegrees + attitude.rollDegrees)))
        }
        .opacity(attitude.isRollReliable ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Corner marks around the subject, and a ring where its focus point could go.
struct SubjectOverlay: View {
    let report: CompositionReport
    let hold: HoldOrientation
    let showsFrame: Bool
    let showsPlacement: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if let subject = report.subject {
                if showsFrame {
                    let box = FrameGeometry.uprightToPreview(subject.bounds, hold: hold)
                    let width = max(box.width * size.width, 24)
                    let height = max(box.height * size.height, 24)
                    CornerMarks()
                        .stroke(Theme.text.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .frame(width: width, height: height)
                        .position(x: box.midX * size.width, y: box.midY * size.height)
                }
                if showsPlacement, needsMove, let target = report.suggestedPoint {
                    let end = place(target, in: size)
                    let start = place(subject.focus, in: size)
                    Path { path in
                        path.move(to: start)
                        path.addLine(to: end)
                    }
                    .stroke(Theme.accent.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [3, 5]))
                    Circle()
                        .strokeBorder(Theme.accent, lineWidth: 2)
                        .frame(width: 34, height: 34)
                        .position(end)
                }
            }
        }
        .animation(.linear(duration: 0.18), value: report.subject)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var needsMove: Bool {
        report.issues.contains { $0.kind == .offsetHorizontally || $0.kind == .offsetVertically }
    }

    private func place(_ point: CGPoint, in size: CGSize) -> CGPoint {
        let mapped = FrameGeometry.uprightToPreview(point, hold: hold)
        return CGPoint(x: mapped.x * size.width, y: mapped.y * size.height)
    }
}

private struct CornerMarks: Shape {
    func path(in rect: CGRect) -> Path {
        let arm = min(16, min(rect.width, rect.height) / 3)
        var path = Path()
        for (x, inwardX) in [(rect.minX, arm), (rect.maxX, -arm)] {
            for (y, inwardY) in [(rect.minY, arm), (rect.maxY, -arm)] {
                path.move(to: CGPoint(x: x + inwardX, y: y))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: y + inwardY))
            }
        }
        return path
    }
}
