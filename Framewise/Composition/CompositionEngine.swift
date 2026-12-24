import Foundation

/// Rule-based composition analysis. It has no learned model and makes no claim to judge beauty:
/// it measures geometry and compares it with common photographic conventions.
struct CompositionEngine {
    /// Thresholds, as fractions of the frame unless noted.
    struct Tuning {
        var tiltStart = 2.0            // degrees
        var tiltClear = 1.0            // degrees, once tilt advice is showing
        var tiltDeliberate = 20.0      // degrees; beyond this, assume it is intentional
        var edge = 0.012
        var headroomMinimum = 0.035
        var headroomMaximum = 0.27
        var anchorTolerance = 0.055
        var anchorClear = 0.035        // once placement advice is showing
        var angleLimit = 20.0          // degrees of camera elevation
    }

    var tuning = Tuning()
    /// Remembered so the suggested position does not hop between two equally close anchors.
    private var lastAnchorX: Double?

    mutating func reset() { lastAnchorX = nil }

    /// - Parameter active: the issue currently on screen. It must be corrected slightly
    ///   beyond the trigger point before it clears, which stops advice from flickering.
    mutating func evaluate(_ frame: FrameObservation, active: CompositionIssueKind?) -> CompositionReport {
        var issues: [CompositionIssue] = []
        if let tilt = tiltIssue(frame.attitude, active: active) { issues.append(tilt) }

        guard let subject = Self.mainSubject(in: frame.subjects) else {
            lastAnchorX = nil
            return CompositionReport(issues: issues, subject: nil, suggestedPoint: nil)
        }

        let framing = framingIssues(subject, isFrontCamera: frame.isFrontCamera, active: active)
        issues += framing
        if let angle = cameraAngleIssue(subject, frame: frame, active: active) { issues.append(angle) }

        let anchorX = chooseAnchor(for: subject)
        // Where to place a subject is meaningless while it is cut off or overflowing the frame.
        let isCut = framing.contains { [.faceCropped, .subjectCropped, .tooLarge].contains($0.kind) }
        if !isCut {
            issues += placementIssues(subject, anchorX: anchorX, frame: frame, active: active)
        }
        return CompositionReport(
            issues: issues,
            subject: subject,
            suggestedPoint: isCut ? nil : CGPoint(x: anchorX, y: suggestedY(for: subject))
        )
    }

    // MARK: Subject selection

    static func mainSubject(in subjects: [DetectedSubject]) -> CompositionSubject? {
        let people = subjects.filter { $0.kind == .person }
        if let largest = people.max(by: { personScale($0) < personScale($1) }) {
            // Passers-by far behind the subject are not part of the group.
            let group = people.filter { personScale($0) >= personScale(largest) * 0.45 }
            if group.count == 1 {
                return CompositionSubject(kind: .person, count: 1, bounds: largest.bounds,
                                          faceBounds: largest.faceBounds, hasBody: largest.hasBody,
                                          confidence: largest.confidence)
            }
            let union = group.dropFirst().reduce(group[0].bounds) { $0.union($1.bounds) }
            return CompositionSubject(kind: .person, count: group.count, bounds: union, faceBounds: nil,
                                      hasBody: group.contains { $0.hasBody },
                                      confidence: group.map(\.confidence).min() ?? 0)
        }
        for kind in [SubjectKind.animal, .salientRegion] {
            let candidates = subjects.filter { $0.kind == kind }
            if let best = candidates.max(by: { area($0.bounds) < area($1.bounds) }) {
                return CompositionSubject(kind: kind, count: 1, bounds: best.bounds, faceBounds: nil,
                                          hasBody: true, confidence: best.confidence)
            }
        }
        return nil
    }

    /// Face height is comparable between people whether or not their body was detected.
    private static func personScale(_ person: DetectedSubject) -> Double {
        if let face = person.faceBounds { return Double(face.height) }
        return Double(person.bounds.height) / 7
    }

    private static func area(_ rect: CGRect) -> Double { Double(rect.width * rect.height) }

    // MARK: Rules

    private func tiltIssue(_ attitude: DeviceAttitude, active: CompositionIssueKind?) -> CompositionIssue? {
        guard attitude.isRollReliable else { return nil }
        let tilt = abs(attitude.rollDegrees)
        let start = active == .tilted ? tuning.tiltClear : tuning.tiltStart
        guard tilt > start, tilt < tuning.tiltDeliberate else { return nil }
        return CompositionIssue(
            kind: .tilted,
            direction: attitude.rollDegrees > 0 ? .counterclockwise : .clockwise,
            severity: min(tilt / 8, 1), confidence: 0.95, basis: .measured, degrees: tilt
        )
    }

    private func framingIssues(_ subject: CompositionSubject, isFrontCamera: Bool,
                               active: CompositionIssueKind?) -> [CompositionIssue] {
        guard subject.kind != .salientRegion else { return [] }
        var issues: [CompositionIssue] = []
        let bounds = subject.bounds
        let edge = tuning.edge
        let left = Double(bounds.minX) <= edge
        let right = Double(bounds.maxX) >= 1 - edge

        func add(_ kind: CompositionIssueKind, _ direction: GuideDirection, _ severity: Double,
                 _ basis: AdviceBasis, scale: Double = 1) {
            issues.append(CompositionIssue(kind: kind, direction: direction, severity: min(max(severity, 0), 1),
                                           confidence: subject.confidence * scale, basis: basis))
        }

        let faceHeight = subject.faceBounds.map { Double($0.height) }
        if (left && right) || (faceHeight ?? 0) > 0.6 {
            add(.tooLarge, .back, 0.9, .measured)
            return issues
        }
        if left || right {
            // Rear: point the camera towards the cut-off side.
            // Front: the person steps away from that side of the mirrored preview.
            add(.subjectCropped, left == isFrontCamera ? .right : .left, 0.8, .measured)
        }

        if let face = subject.faceBounds, Double(face.minY) <= edge {
            add(.faceCropped, .up, 1, .measured)
            return issues
        }

        // Headroom is only a sensible idea for people shown upright in the frame.
        guard subject.kind == .person else { return issues }
        let headTop = self.headTop(of: subject)
        let isTightCloseUp = (faceHeight ?? 0) > 0.33
        let minimum = tuning.headroomMinimum + (active == .headroomTight ? 0.02 : 0)
        let maximum = tuning.headroomMaximum - (active == .headroomExcessive ? 0.03 : 0)
        if headTop < minimum, !isTightCloseUp {
            add(.headroomTight, .up, 1 - headTop / minimum, .suggestion, scale: 0.9)
        } else if headTop > maximum, isProminent(subject) {
            add(.headroomExcessive, .down, (headTop - maximum) / 0.25 + 0.3, .suggestion, scale: 0.9)
        }

        if isTooSmall(subject, relaxed: active == .tooSmall) {
            add(.tooSmall, .closer, 0.5, .suggestion, scale: 0.85)
        }
        return issues
    }

    private func cameraAngleIssue(_ subject: CompositionSubject, frame: FrameObservation,
                                  active: CompositionIssueKind?) -> CompositionIssue? {
        // A raised selfie is usually deliberate, and an animal's height matters as much as a face's.
        guard !frame.isFrontCamera, subject.kind != .salientRegion, isProminent(subject) else { return nil }
        let elevation = frame.attitude.elevationDegrees
        let slack = (active == .cameraTooHigh || active == .cameraTooLow) ? 5.0 : 0
        guard abs(elevation) > tuning.angleLimit - slack, abs(elevation) < 65 else { return nil }
        return CompositionIssue(
            kind: elevation < 0 ? .cameraTooHigh : .cameraTooLow,
            direction: elevation < 0 ? .down : .up,
            severity: min((abs(elevation) - tuning.angleLimit + 5) / 30, 1),
            confidence: subject.confidence * 0.85, basis: .suggestion
        )
    }

    private func placementIssues(_ subject: CompositionSubject, anchorX: Double, frame: FrameObservation,
                                 active: CompositionIssueKind?) -> [CompositionIssue] {
        var issues: [CompositionIssue] = []
        // A prominent region is a weaker reading of "the subject" than a detected person or animal.
        let scale = subject.kind == .salientRegion ? 0.8 : 0.9

        let shiftX = anchorX - Double(subject.focus.x)
        let toleranceX = active == .offsetHorizontally ? tuning.anchorClear : tuning.anchorTolerance
        if abs(shiftX) > toleranceX {
            // Rear camera: turning left moves the subject right in the frame.
            // Front camera: the preview is a mirror, so the person simply moves that way.
            let subjectMovesRight = shiftX > 0
            issues.append(CompositionIssue(
                kind: .offsetHorizontally,
                direction: subjectMovesRight == frame.isFrontCamera ? .right : .left,
                severity: min(abs(shiftX) / 0.25, 1), confidence: subject.confidence * scale, basis: .suggestion
            ))
        }

        // People are judged on headroom instead of vertical position.
        if subject.kind != .person {
            let shiftY = suggestedY(for: subject) - Double(subject.focus.y)
            let toleranceY = active == .offsetVertically ? 0.06 : 0.09
            if abs(shiftY) > toleranceY {
                issues.append(CompositionIssue(
                    kind: .offsetVertically, direction: shiftY > 0 ? .up : .down,
                    severity: min(abs(shiftY) / 0.3, 1), confidence: subject.confidence * scale, basis: .suggestion
                ))
            }
        }
        return issues
    }

    // MARK: Measurements

    /// Top of the head. Vision's face box starts around the brow, so hair is estimated without a body.
    func headTop(of subject: CompositionSubject) -> Double {
        if subject.hasBody { return max(0, Double(subject.bounds.minY)) }
        return max(0, Double(subject.bounds.minY - subject.bounds.height * 0.35))
    }

    private func isProminent(_ subject: CompositionSubject) -> Bool {
        if let face = subject.faceBounds, Double(face.height) > 0.09 { return true }
        return subject.hasBody && Double(subject.bounds.height) > 0.4
    }

    private func isTooSmall(_ subject: CompositionSubject, relaxed: Bool) -> Bool {
        let margin = relaxed ? 1.15 : 1
        if subject.hasBody { return Double(subject.bounds.height) < 0.24 * margin }
        return Double(subject.bounds.height) < 0.05 * margin
    }

    private mutating func chooseAnchor(for subject: CompositionSubject) -> Double {
        let centreOnly = subject.count > 1 || Double(subject.bounds.width) > 0.5
            || Double(subject.faceBounds?.width ?? 0) > 0.3
        let anchors = centreOnly ? [0.5] : [1.0 / 3, 0.5, 2.0 / 3]
        let x = Double(subject.focus.x)
        var best = anchors.min { abs($0 - x) < abs($1 - x) } ?? 0.5
        if let last = lastAnchorX, anchors.contains(last), abs(last - x) < abs(best - x) + 0.05 { best = last }
        lastAnchorX = best
        return best
    }

    private func suggestedY(for subject: CompositionSubject) -> Double {
        let y = Double(subject.focus.y)
        guard subject.kind != .person else { return y }
        return [1.0 / 3, 0.5, 2.0 / 3].min { abs($0 - y) < abs($1 - y) } ?? 0.5
    }
}
