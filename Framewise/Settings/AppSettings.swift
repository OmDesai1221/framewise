import Foundation
import Observation

/// User preferences, kept in UserDefaults on this device.
@MainActor
@Observable
final class AppSettings {
    var analysisRate: AnalysisRate { didSet { defaults.set(analysisRate.rawValue, forKey: Key.analysisRate) } }
    var feedbackPace: FeedbackPace { didSet { defaults.set(feedbackPace.rawValue, forKey: Key.feedbackPace) } }
    var haptics: Bool { didSet { defaults.set(haptics, forKey: Key.haptics) } }
    var showsReasons: Bool { didSet { defaults.set(showsReasons, forKey: Key.showsReasons) } }
    var copiesToPhotos: Bool { didSet { defaults.set(copiesToPhotos, forKey: Key.copiesToPhotos) } }
    var showsGrid: Bool { didSet { defaults.set(showsGrid, forKey: Key.showsGrid) } }
    var showsLevel: Bool { didSet { defaults.set(showsLevel, forKey: Key.showsLevel) } }
    var showsSubjectFrame: Bool { didSet { defaults.set(showsSubjectFrame, forKey: Key.showsSubjectFrame) } }
    var showsPlacement: Bool { didSet { defaults.set(showsPlacement, forKey: Key.showsPlacement) } }

    @ObservationIgnored private let defaults: UserDefaults

    private enum Key {
        static let analysisRate = "analysisRate"
        static let feedbackPace = "feedbackPace"
        static let haptics = "haptics"
        static let showsReasons = "showsReasons"
        static let copiesToPhotos = "copiesToPhotos"
        static let showsGrid = "showsGrid"
        static let showsLevel = "showsLevel"
        static let showsSubjectFrame = "showsSubjectFrame"
        static let showsPlacement = "showsPlacement"
    }

    init(defaults: UserDefaults = .standard) {
        func flag(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }
        self.defaults = defaults
        analysisRate = defaults.string(forKey: Key.analysisRate).flatMap(AnalysisRate.init(rawValue:)) ?? .balanced
        feedbackPace = defaults.string(forKey: Key.feedbackPace).flatMap(FeedbackPace.init(rawValue:)) ?? .standard
        haptics = flag(Key.haptics, true)
        showsReasons = flag(Key.showsReasons, true)
        copiesToPhotos = flag(Key.copiesToPhotos, false)
        showsGrid = flag(Key.showsGrid, true)
        showsLevel = flag(Key.showsLevel, true)
        showsSubjectFrame = flag(Key.showsSubjectFrame, true)
        showsPlacement = flag(Key.showsPlacement, true)
    }
}
