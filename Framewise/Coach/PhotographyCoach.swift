import Foundation

enum CoachState: Sendable, Equatable {
    /// Nothing recognisable in view.
    case searching
    /// A subject is in view, but there is nothing confident to say about it.
    case observing
    case advice(Instruction)
    case goodFraming
}

/// How quickly and how often the coach speaks.
enum FeedbackPace: String, CaseIterable, Identifiable, Sendable {
    case calm, standard, quick

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calm: return "Calm"
        case .standard: return "Standard"
        case .quick: return "Quick"
        }
    }

    var timeScale: Double {
        switch self {
        case .calm: return 1.6
        case .standard: return 1
        case .quick: return 0.6
        }
    }
}

/// Chooses at most one instruction at a time and decides when it may appear, change or repeat.
struct PhotographyCoach {
    struct Tuning {
        var confidenceThreshold = 0.5
        /// An issue must last this long before it is mentioned.
        var appearDelay: TimeInterval = 0.6
        /// An instruction stays at least this long before a more important one replaces it.
        var minimumDisplay: TimeInterval = 1.8
        /// An issue must be gone this long before its instruction clears.
        var clearDelay: TimeInterval = 0.35
        /// A corrected issue is not raised again for this long.
        var repeatCooldown: TimeInterval = 4
        /// Advice ignored for this long is taken as the photographer's choice…
        var ignoredAfter: TimeInterval = 9
        /// …and is not repeated for this long.
        var ignoredCooldown: TimeInterval = 25
        var goodDelay: TimeInterval = 0.8
        /// How much more important a rival must be to interrupt.
        var interruptMargin = 0.12
    }

    private struct Key: Hashable {
        var kind: CompositionIssueKind
        var direction: GuideDirection
        init(_ issue: CompositionIssue) { kind = issue.kind; direction = issue.direction }
    }

    private struct Sighting {
        var since: TimeInterval
        var last: TimeInterval
    }

    var tuning = Tuning()
    var pace: FeedbackPace = .standard

    private(set) var state: CoachState = .searching
    private var shown: (key: Key, since: TimeInterval)?
    private var sightings: [Key: Sighting] = [:]
    private var silencedUntil: [Key: TimeInterval] = [:]
    private var cleanSince: TimeInterval?

    var activeKind: CompositionIssueKind? { shown?.key.kind }

    mutating func reset() {
        state = .searching
        shown = nil
        sightings = [:]
        silencedUntil = [:]
        cleanSince = nil
    }

    /// Higher means more worth fixing first: lost content, then level, then taste.
    static func importance(of issue: CompositionIssue) -> Double {
        let base: Double
        switch issue.kind {
        case .faceCropped: base = 1.0
        case .tooLarge: base = 0.9
        case .subjectCropped: base = 0.85
        case .tilted: base = 0.72
        case .headroomTight, .headroomExcessive: base = 0.62
        case .tooSmall: base = 0.6
        case .offsetHorizontally: base = 0.58
        case .cameraTooHigh, .cameraTooLow: base = 0.52
        case .offsetVertically: base = 0.42
        }
        return base * (0.7 + 0.3 * issue.severity)
    }

    mutating func update(_ report: CompositionReport, time: TimeInterval, isFrontCamera: Bool) -> CoachState {
        let scale = pace.timeScale
        let credible = report.issues.filter { $0.confidence >= tuning.confidenceThreshold }
        noteSightings(credible, time: time, gap: tuning.clearDelay * scale)
        silencedUntil = silencedUntil.filter { $0.value > time }

        let ranked = credible
            .filter { issue in
                let key = Key(issue)
                guard silencedUntil[key] == nil, let seen = sightings[key] else { return false }
                return key == shown?.key || time - seen.since >= tuning.appearDelay * scale
            }
            .sorted { Self.importance(of: $0) > Self.importance(of: $1) }

        if let current = shown {
            if let issue = credible.first(where: { Key($0) == current.key }) {
                let displayed = time - current.since
                if displayed >= tuning.ignoredAfter * scale {
                    silencedUntil[current.key] = time + tuning.ignoredCooldown
                    shown = nil
                } else if let rival = ranked.first, Key(rival) != current.key,
                          displayed >= tuning.minimumDisplay * scale,
                          Self.importance(of: rival) > Self.importance(of: issue) + tuning.interruptMargin {
                    shown = (Key(rival), time)
                }
            } else if sightings[current.key] == nil {
                silencedUntil[current.key] = time + tuning.repeatCooldown * scale
                shown = nil
            }
        }

        if shown == nil, let next = ranked.first(where: { silencedUntil[Key($0)] == nil }) {
            shown = (Key(next), time)
        }

        // Praise needs a subject and no credible issue at all, including silenced ones.
        if report.subject != nil, credible.isEmpty {
            cleanSince = cleanSince ?? time
        } else {
            cleanSince = nil
        }

        if let current = shown {
            if let issue = credible.first(where: { Key($0) == current.key }) {
                state = .advice(InstructionWriter.instruction(for: issue, subject: report.subject, isFrontCamera: isFrontCamera))
            }
            // Otherwise the issue just vanished: keep the text until the clear delay passes.
        } else if let cleanSince, time - cleanSince >= tuning.goodDelay * scale {
            state = .goodFraming
        } else {
            state = report.subject == nil ? .searching : .observing
        }
        return state
    }

    private mutating func noteSightings(_ issues: [CompositionIssue], time: TimeInterval, gap: TimeInterval) {
        for issue in issues {
            let key = Key(issue)
            sightings[key] = Sighting(since: sightings[key]?.since ?? time, last: time)
        }
        sightings = sightings.filter { time - $0.value.last < gap }
    }
}
