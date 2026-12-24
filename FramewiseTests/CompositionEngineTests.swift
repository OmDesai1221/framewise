import XCTest
@testable import Framewise

final class CompositionEngineTests: XCTestCase {
    func testWellPlacedPersonHasNoIssues() {
        for x in [1.0 / 3, 0.5, 2.0 / 3] {
            XCTAssertEqual(issues(frame([person(centreX: x, top: 0.12, height: 0.75)])), [], "anchor \(x)")
        }
    }

    func testEmptySceneGivesNoSubjectAdvice() {
        XCTAssertEqual(issues(frame([])), [])
    }

    func testTiltDirectionAndAmount() {
        let clockwise = issues(frame([], roll: 4)).first
        XCTAssertEqual(clockwise?.direction, .counterclockwise)
        XCTAssertEqual(clockwise?.degrees ?? 0, 4, accuracy: 0.001)
        XCTAssertEqual(issues(frame([], roll: -4)).first?.direction, .clockwise)
        XCTAssertTrue(issues(frame([], roll: 1.5)).isEmpty)
        XCTAssertTrue(issues(frame([], roll: 30)).isEmpty, "A strong tilt is treated as deliberate")
    }

    func testTiltAdviceNeedsMoreThanTheTriggerPointToClear() {
        XCTAssertFalse(issues(frame([], roll: 1.5), active: .tilted).isEmpty)
        XCTAssertTrue(issues(frame([], roll: 0.8), active: .tilted).isEmpty)
    }

    func testSubjectNearLeftEdgeRearCameraPointsLeft() {
        let found = issues(frame([person(centreX: 0.2, top: 0.12, height: 0.75)]))
        XCTAssertEqual(found.map(\.kind), [.offsetHorizontally])
        XCTAssertEqual(found.first?.direction, .left)
    }

    func testSubjectNearLeftEdgeSelfieMovesRight() {
        let found = issues(frame([person(centreX: 0.2, top: 0.12, height: 0.75)], front: true))
        XCTAssertEqual(found.first?.direction, .right)
    }

    func testCroppedSubjectSuppressesPlacementAdvice() {
        let found = issues(frame([person(centreX: 0.1, top: 0.12, height: 0.75)]))
        XCTAssertEqual(found.map(\.kind), [.subjectCropped])
        XCTAssertEqual(found.first?.direction, .left)
        XCTAssertEqual(issues(frame([person(centreX: 0.1, top: 0.12, height: 0.75)], front: true)).first?.direction, .right)
    }

    func testHeadroom() {
        XCTAssertEqual(issues(frame([person(centreX: 0.5, top: 0.01, height: 0.9)])).map(\.kind), [.headroomTight])
        XCTAssertEqual(issues(frame([person(centreX: 0.5, top: 0.4, height: 0.6)])).map(\.kind), [.headroomExcessive])
    }

    func testFaceCutOffAtTop() {
        let subject = DetectedSubject(kind: .person, bounds: rect(0.3, 0, 0.4, 0.9), faceBounds: rect(0.42, 0, 0.16, 0.12),
                                      hasBody: true, confidence: 0.9)
        XCTAssertEqual(issues(frame([subject])).map(\.kind), [.faceCropped])
    }

    func testTightCloseUpMayCropHair() {
        let face = DetectedSubject(kind: .person, bounds: rect(0.3, 0.1, 0.4, 0.4), faceBounds: rect(0.3, 0.1, 0.4, 0.4),
                                   hasBody: false, confidence: 0.95)
        XCTAssertEqual(issues(frame([face])), [])
    }

    func testDistantPersonIsTooSmall() {
        XCTAssertEqual(issues(frame([person(centreX: 0.5, top: 0.5, height: 0.15, width: 0.06)])).map(\.kind), [.tooSmall])
    }

    func testPersonFillingTheFrameIsTooLarge() {
        XCTAssertEqual(issues(frame([person(centreX: 0.5, top: 0.05, height: 0.95, width: 1)])).map(\.kind), [.tooLarge])
    }

    func testLookingDownOnAPerson() {
        let subject = person(centreX: 0.5, top: 0.12, height: 0.75)
        XCTAssertEqual(issues(frame([subject], elevation: -30)).map(\.kind), [.cameraTooHigh])
        XCTAssertEqual(issues(frame([subject], elevation: 30)).map(\.kind), [.cameraTooLow])
        XCTAssertEqual(issues(frame([subject], elevation: -30, front: true)), [])
    }

    func testGroupIsCentredAndIgnoresPassersBy() {
        let pair = [person(centreX: 0.25, top: 0.15, height: 0.7), person(centreX: 0.5, top: 0.15, height: 0.7)]
        let passerBy = person(centreX: 0.95, top: 0.4, height: 0.12, width: 0.05)
        var engine = CompositionEngine()
        let report = engine.evaluate(frame(pair + [passerBy]), active: nil)
        XCTAssertEqual(report.subject?.count, 2)
        XCTAssertEqual(Double(report.suggestedPoint?.x ?? 0), 0.5)
        XCTAssertEqual(report.issues.map(\.kind), [.offsetHorizontally])
    }

    func testRegionTouchingTheEdgeIsNotCalledCropped() {
        let kinds = issues(frame([region(rect(0, 0.2, 0.6, 0.6))])).map(\.kind)
        XCTAssertFalse(kinds.contains(.subjectCropped))
        XCTAssertFalse(kinds.contains(.headroomExcessive))
    }

    func testObjectLowInFrameTiltsCameraDown() {
        let found = issues(frame([region(rect(0.4, 0.78, 0.2, 0.2))]))
        XCTAssertEqual(found.map(\.kind), [.offsetVertically])
        XCTAssertEqual(found.first?.direction, .down)
    }

    func testAnchorDoesNotHopBetweenNeighbours() {
        var engine = CompositionEngine()
        func anchor(_ x: Double) -> Double {
            Double(engine.evaluate(frame([person(centreX: x, top: 0.12, height: 0.75)]), active: nil).suggestedPoint!.x)
        }
        XCTAssertEqual(anchor(0.40), 1.0 / 3, accuracy: 0.001)
        XCTAssertEqual(anchor(0.425), 1.0 / 3, accuracy: 0.001)
        XCTAssertEqual(anchor(0.48), 0.5, accuracy: 0.001)
    }

    func testMeasuredFactsAndSuggestionsAreLabelledApart() {
        XCTAssertEqual(issues(frame([], roll: 5)).first?.basis, .measured)
        XCTAssertEqual(issues(frame([person(centreX: 0.2, top: 0.12, height: 0.75)])).first?.basis, .suggestion)
    }
}
