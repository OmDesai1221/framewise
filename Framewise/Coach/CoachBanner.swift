import SwiftUI

/// The single live instruction.
struct CoachBanner: View {
    let state: CoachState
    let isPaused: Bool
    let isCoolingDown: Bool
    let showsReason: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.headline)
                    .fontWidth(.expanded)
                    .foregroundStyle(isQuiet ? Theme.secondaryText : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 0)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .animation(.easeOut(duration: 0.2), value: headline)
        .accessibilityElement(children: .combine)
        .onChange(of: headline) { _, new in
            if !isQuiet { AccessibilityNotification.Announcement(new).post() }
        }
    }

    private var isOff: Bool { isPaused || isCoolingDown }

    private var isQuiet: Bool {
        isOff || state == .searching || state == .observing
    }

    private var headline: String {
        if isCoolingDown { return "Guidance off while the phone cools" }
        if isPaused { return "Guidance paused" }
        switch state {
        case .searching: return "Looking for a subject"
        case .observing: return "Watching the frame"
        case .goodFraming: return "Good framing. Hold this."
        case .advice(let instruction): return instruction.headline
        }
    }

    private var detail: String? {
        guard showsReason, !isOff, case .advice(let instruction) = state else { return nil }
        return instruction.basis == .suggestion ? "Suggestion: \(instruction.reason)" : instruction.reason
    }

    private var color: Color {
        if isQuiet { return Theme.secondaryText }
        return state == .goodFraming ? Theme.good : Theme.accent
    }

    private var symbol: String {
        if isCoolingDown { return "thermometer.high" }
        if isPaused { return "pause.fill" }
        switch state {
        case .searching: return "viewfinder"
        case .observing: return "eye"
        case .goodFraming: return "checkmark"
        case .advice(let instruction):
            switch instruction.direction {
            case .left: return "arrow.left"
            case .right: return "arrow.right"
            case .up: return "arrow.up"
            case .down: return "arrow.down"
            case .closer: return "arrow.up.left.and.arrow.down.right"
            case .back: return "arrow.down.right.and.arrow.up.left"
            case .clockwise: return "arrow.clockwise"
            case .counterclockwise: return "arrow.counterclockwise"
            }
        }
    }
}
