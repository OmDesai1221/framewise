import XCTest
@testable import Framewise

final class GeometryTests: XCTestCase {
    private func attitude(_ x: Double, _ y: Double, _ z: Double, previous: HoldOrientation = .portrait,
                          front: Bool = false) -> DeviceAttitude {
        AttitudeCalculator.attitude(gravityX: x, gravityY: y, gravityZ: z, previousHold: previous, isFrontCamera: front)
    }

    func testUprightPhoneIsLevel() {
        let result = attitude(0, -1, 0)
        XCTAssertEqual(result.hold, .portrait)
        XCTAssertEqual(result.rollDegrees, 0, accuracy: 0.001)
        XCTAssertEqual(result.elevationDegrees, 0, accuracy: 0.001)
    }

    func testClockwiseTiltIsPositive() {
        let angle = 5.0 * .pi / 180
        XCTAssertEqual(attitude(sin(angle), -cos(angle), 0).rollDegrees, 5, accuracy: 0.001)
    }

    func testHoldFollowsGravity() {
        XCTAssertEqual(attitude(-1, 0, 0).hold, .landscapeLeft)
        XCTAssertEqual(attitude(1, 0, 0).hold, .landscapeRight)
        XCTAssertEqual(attitude(0, 1, 0).hold, .portraitUpsideDown)
    }

    func testRollIsMeasuredFromCurrentLandscapeHold() {
        let angle = 93.0 * .pi / 180
        let result = attitude(sin(angle), -cos(angle), 0, previous: .landscapeRight)
        XCTAssertEqual(result.hold, .landscapeRight)
        XCTAssertEqual(result.rollDegrees, 3, accuracy: 0.001)
    }

    func testDiagonalHoldDoesNotFlicker() {
        let angle = 50.0 * .pi / 180
        XCTAssertEqual(attitude(sin(angle), -cos(angle), 0, previous: .portrait).hold, .portrait)
        XCTAssertEqual(attitude(sin(angle), -cos(angle), 0, previous: .landscapeRight).hold, .landscapeRight)
    }

    func testFlatPhoneHasNoReliableRollAndKeepsHold() {
        let result = attitude(0.05, 0.05, -0.99, previous: .landscapeLeft)
        XCTAssertFalse(result.isRollReliable)
        XCTAssertEqual(result.hold, .landscapeLeft)
    }

    func testElevationIsOppositeForFrontCamera() {
        // Screen tipped upwards: the rear camera looks down, the front camera looks up.
        XCTAssertEqual(attitude(0, -0.866, -0.5).elevationDegrees, -30, accuracy: 0.1)
        XCTAssertEqual(attitude(0, -0.866, -0.5, front: true).elevationDegrees, 30, accuracy: 0.1)
    }

    func testVisionRectIsFlippedVertically() {
        let result = FrameGeometry.fromVision(rect(0.1, 0.7, 0.2, 0.2))
        XCTAssertEqual(Double(result.minY), 0.1, accuracy: 0.0001)
        XCTAssertEqual(Double(result.minX), 0.1, accuracy: 0.0001)
    }

    func testLandscapeMappingPutsWorldTopOnTheCorrectPreviewEdge() {
        let topCentre = CGPoint(x: 0.5, y: 0)
        // Top of the phone points left, so the preview's right edge faces up.
        XCTAssertEqual(FrameGeometry.uprightToPreview(topCentre, hold: .landscapeLeft), CGPoint(x: 1, y: 0.5))
        XCTAssertEqual(FrameGeometry.uprightToPreview(topCentre, hold: .landscapeRight), CGPoint(x: 0, y: 0.5))
        XCTAssertEqual(FrameGeometry.uprightToPreview(topCentre, hold: .portraitUpsideDown), CGPoint(x: 0.5, y: 1))
    }

    func testLandscapeRectSwapsSides() {
        let mapped = FrameGeometry.uprightToPreview(rect(0.1, 0.2, 0.3, 0.4), hold: .landscapeLeft)
        XCTAssertEqual(Double(mapped.width), 0.4, accuracy: 0.0001)
        XCTAssertEqual(Double(mapped.height), 0.3, accuracy: 0.0001)
        XCTAssertEqual(Double(mapped.minX), 0.4, accuracy: 0.0001)
        XCTAssertEqual(Double(mapped.minY), 0.1, accuracy: 0.0001)
    }

    func testAnalysisSlowsThenStopsAsThePhoneHeats() {
        XCTAssertEqual(AnalysisRatePolicy.interval(for: .balanced, heat: .normal), 0.2)
        XCTAssertEqual(AnalysisRatePolicy.interval(for: .responsive, heat: .serious), 0.5)
        XCTAssertNil(AnalysisRatePolicy.interval(for: .balanced, heat: .critical))
    }
}
