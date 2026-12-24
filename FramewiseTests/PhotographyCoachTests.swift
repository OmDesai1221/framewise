import XCTest
@testable import Framewise

/// Plays scenes through the engine and coach at 5 analysed frames per second.
private struct Rehearsal {
    var engine = CompositionEngine()
    var coach = PhotographyCoach()
    var time: TimeInterval = 0

    @discardableResult
    mutating func play(_ seconds: TimeInterval, _ make: (Int) -> FrameObservation) -> [CoachState] {
        (0..<Int((seconds * 5).rounded())).map { index in
            time += 0.2
            let report = engine.evaluate(make(index), active: coach.activeKind)
            return coach.update(report, time: time, isFrontCamera: false)
        }
    }

    @discardableResult
    mutating func hold(_ seconds: TimeInterval, _ frame: FrameObservation) -> [CoachState] { play(seconds) { _ in frame } }
}

private extension CoachState {
    var kind: CompositionIssueKind? {
        if case .advice(let instruction) = self { return instruction.kind }
        return nil
    }
}

final class PhotographyCoachTests: XCTestCase {
    private let good = frame([person(centreX: 0.5, top: 0.12, height: 0.75)])
    private let offset = frame([person(centreX: 0.2, top: 0.12, height: 0.75)])
    private let tilted = frame([person(centreX: 0.5, top: 0.12, height: 0.75)], roll: 6)
    private let empty = frame([])

    func testEmptySceneIsSearchingNotPraised() {
        var rehearsal = Rehearsal()
        XCTAssertTrue(rehearsal.hold(5, empty).allSatisfy { $0 == .searching })
    }

    func testAdviceWaitsForTheIssueToPersist() {
        var rehearsal = Rehearsal()
        XCTAssertNil(rehearsal.hold(0.4, tilted).last?.kind)
        XCTAssertEqual(rehearsal.hold(0.6, tilted).last?.kind, .tilted)
    }

    func testMomentaryGlitchIsNeverMentioned() {
        var rehearsal = Rehearsal()
        rehearsal.hold(2, good)
        rehearsal.hold(0.2, tilted)
        XCTAssertTrue(rehearsal.hold(2, good).allSatisfy { $0.kind == nil })
    }

    func testFixingTheIssueLeadsToGoodFraming() {
        var rehearsal = Rehearsal()
        rehearsal.hold(2, offset)
        XCTAssertEqual(rehearsal.coach.activeKind, .offsetHorizontally)
        XCTAssertEqual(rehearsal.hold(2, good).last, .goodFraming)
    }

    func testMoreImportantIssueInterruptsAfterMinimumDisplay() {
        var rehearsal = Rehearsal()
        rehearsal.hold(1, offset)
        let states = rehearsal.hold(3, frame([person(centreX: 0.1, top: 0.12, height: 0.75)]))
        XCTAssertEqual(states.last?.kind, .subjectCropped)
    }

    func testIgnoredAdviceStopsAndIsNotReplacedByPraise() {
        var rehearsal = Rehearsal()
        let states = rehearsal.hold(20, offset)
        XCTAssertEqual(states[20].kind, .offsetHorizontally)
        XCTAssertEqual(states.last, .observing)
        XCTAssertFalse(states.contains(.goodFraming))
    }

    func testCorrectedIssueIsNotRepeatedStraightAway() {
        var rehearsal = Rehearsal()
        rehearsal.hold(2, offset)
        rehearsal.hold(1, good)
        XCTAssertTrue(rehearsal.hold(2, offset).allSatisfy { $0.kind == nil })
        XCTAssertEqual(rehearsal.hold(4, offset).last?.kind, .offsetHorizontally)
    }

    func testNoFlickerWhenHoveringAtTheThreshold() {
        var rehearsal = Rehearsal()
        // Roll wavers either side of the 2 degree trigger.
        let states = rehearsal.play(8) { frame([person(centreX: 0.5, top: 0.12, height: 0.75)], roll: $0.isMultiple(of: 2) ? 2.2 : 1.8) }
        let changes = zip(states, states.dropFirst()).filter { $0.kind != $1.kind }.count
        XCTAssertLessThanOrEqual(changes, 1)
    }

    func testLowConfidenceSubjectGetsNoAdvice() {
        var rehearsal = Rehearsal()
        let states = rehearsal.hold(3, frame([person(centreX: 0.2, top: 0.12, height: 0.75, confidence: 0.5)]))
        XCTAssertTrue(states.allSatisfy { $0.kind == nil })
    }

    func testAdviceIsWordedForTheCamera() {
        let issue = issues(offset).first!
        XCTAssertEqual(InstructionWriter.instruction(for: issue, subject: nil, isFrontCamera: false).headline, "Point the camera left")
        let selfie = issues(frame([person(centreX: 0.2, top: 0.12, height: 0.75)], front: true)).first!
        XCTAssertEqual(InstructionWriter.instruction(for: selfie, subject: nil, isFrontCamera: true).headline, "Move to your right")
    }
}
