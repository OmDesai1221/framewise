import XCTest
@testable import Framewise

final class SubjectTests: XCTestCase {
    func testFaceJoinsItsBody() {
        let people = SubjectAssembler.people(
            faces: [.init(rect: rect(0.45, 0.2, 0.1, 0.1), confidence: 0.9)],
            bodies: [.init(rect: rect(0.35, 0.15, 0.3, 0.8), confidence: 0.8)]
        )
        XCTAssertEqual(people.count, 1)
        XCTAssertNotNil(people[0].faceBounds)
        XCTAssertEqual(people[0].confidence, 0.9)
    }

    func testFaceWithoutBodyIsStillAPerson() {
        let people = SubjectAssembler.people(faces: [.init(rect: rect(0.4, 0.3, 0.2, 0.2), confidence: 0.9)], bodies: [])
        XCTAssertEqual(people.count, 1)
        XCTAssertFalse(people[0].hasBody)
    }

    func testTwoPeopleKeepTheirOwnFaces() {
        let people = SubjectAssembler.people(
            faces: [.init(rect: rect(0.7, 0.2, 0.08, 0.08), confidence: 0.9), .init(rect: rect(0.2, 0.2, 0.08, 0.08), confidence: 0.9)],
            bodies: [.init(rect: rect(0.1, 0.15, 0.3, 0.8), confidence: 0.9), .init(rect: rect(0.6, 0.15, 0.3, 0.8), confidence: 0.9)]
        )
        XCTAssertEqual(people.count, 2)
        for one in people { XCTAssertTrue(one.bounds.contains(one.faceBounds!)) }
    }

    func testUncertainDetectionsAreDropped() {
        XCTAssertTrue(SubjectAssembler.people(faces: [.init(rect: rect(0, 0, 0.1, 0.1), confidence: 0.3)], bodies: []).isEmpty)
    }

    func testTrackerSmoothsJitter() {
        var tracker = SubjectTracker()
        _ = tracker.update([person(centreX: 0.5, top: 0.1, height: 0.8)], time: 0)
        let result = tracker.update([person(centreX: 0.54, top: 0.1, height: 0.8)], time: 0.1)
        XCTAssertGreaterThan(Double(result[0].bounds.midX), 0.5)
        XCTAssertLessThan(Double(result[0].bounds.midX), 0.54)
    }

    func testTrackerBridgesOneMissedFrameThenLetsGo() {
        var tracker = SubjectTracker()
        _ = tracker.update([person(centreX: 0.5, top: 0.1, height: 0.8)], time: 0)
        XCTAssertEqual(tracker.update([], time: 0.2).count, 1)
        XCTAssertEqual(tracker.update([], time: 1).count, 0)
    }

    func testRealSubjectReplacesProminentRegionImmediately() {
        var tracker = SubjectTracker()
        _ = tracker.update([region(rect(0.3, 0.3, 0.3, 0.3))], time: 0)
        let result = tracker.update([person(centreX: 0.5, top: 0.1, height: 0.8)], time: 0.1)
        XCTAssertEqual(result.map(\.kind), [.person])
    }
}
