import AVFoundation
import os

struct AnalysedFrame: Sendable {
    var subjects: [DetectedSubject]
    var time: TimeInterval
    var hold: HoldOrientation
    var isFrontCamera: Bool
}

/// Receives every camera frame, analyses only a few per second and drops the rest at once.
/// Analysis runs on the frame queue, so while one frame is being analysed iOS discards the
/// others instead of queueing them. The on-screen preview is separate and never waits.
final class FrameProcessor: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    struct Configuration: Sendable {
        /// Nil stops analysis.
        var interval: TimeInterval?
        var hold: HoldOrientation = .portrait
        var isFrontCamera = false
    }

    /// Called on the frame queue.
    var onResult: (@Sendable (AnalysedFrame) -> Void)?

    private let vision = VisionService()
    private let configuration = OSAllocatedUnfairLock(initialState: Configuration())
    /// Only touched on the frame queue.
    private var lastAnalysis: TimeInterval = 0

    func update(_ change: @Sendable (inout Configuration) -> Void) {
        configuration.withLock { change(&$0) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let current = configuration.withLock { $0 }
        let now = ProcessInfo.processInfo.systemUptime
        guard let interval = current.interval, now - lastAnalysis >= interval,
              let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastAnalysis = now

        autoreleasepool {
            let subjects = vision.subjects(in: pixels, hold: current.hold)
            onResult?(AnalysedFrame(subjects: subjects, time: now, hold: current.hold, isFrontCamera: current.isFrontCamera))
        }
    }
}
