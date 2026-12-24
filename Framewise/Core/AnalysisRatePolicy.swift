import Foundation

/// How often frames are analysed. The preview always runs at full frame rate.
enum AnalysisRate: String, CaseIterable, Identifiable, Sendable {
    case batterySaver, balanced, responsive

    var id: String { rawValue }

    var framesPerSecond: Double {
        switch self {
        case .batterySaver: return 2
        case .balanced: return 5
        case .responsive: return 8
        }
    }

    var title: String {
        switch self {
        case .batterySaver: return "Battery saver"
        case .balanced: return "Balanced"
        case .responsive: return "Responsive"
        }
    }
}

enum HeatLevel: Sendable, Equatable {
    case normal, serious, critical
}

enum AnalysisRatePolicy {
    /// Seconds between analysed frames, or nil when analysis must stop so the phone can cool.
    static func interval(for rate: AnalysisRate, heat: HeatLevel) -> TimeInterval? {
        switch heat {
        case .normal: return 1 / rate.framesPerSecond
        case .serious: return 1 / min(rate.framesPerSecond, 2)
        case .critical: return nil
        }
    }
}
