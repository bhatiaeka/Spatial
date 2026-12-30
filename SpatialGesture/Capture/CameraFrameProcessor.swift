import AVFoundation

/// Finds the hand in camera frames on the capture queue.
///
/// Not `Sendable`: AVFoundation calls it on the capture queue, and its owner, `CameraCaptureSession`,
/// runs on that same queue.
final class CameraFrameProcessor: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    /// Frames arrive a few milliseconds early or late, so one that is nearly due counts as due.
    private static let schedulingToleranceSeconds = 0.010

    var inferenceFramesPerSecond: Double

    private let detector: HandPoseDetector
    private var frameBuilder: HandFrameBuilder
    private var lastInferenceTime: Date?
    /// Only asked for its clock.
    private let session: AVCaptureSession
    private let pictures: AsyncStream<CameraPicture>.Continuation
    private let errors: AsyncStream<CaptureError?>.Continuation
    private var isDetectionFailing = false

    init(
        config: GestureConfig,
        session: AVCaptureSession,
        pictures: AsyncStream<CameraPicture>.Continuation,
        errors: AsyncStream<CaptureError?>.Continuation
    ) {
        inferenceFramesPerSecond = config.idleInferenceFramesPerSecond
        detector = HandPoseDetector(minJointConfidence: config.minJointConfidence)
        frameBuilder = HandFrameBuilder(
            filterParameters: config.smoothing,
            maximumGapSeconds: config.maxReadingGapSeconds
        )
        self.session = session
        self.pictures = pictures
        self.errors = errors
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let capturedAt = Self.captureTime(of: sampleBuffer)
        guard isInferenceDue(at: capturedAt), let imageBuffer = sampleBuffer.imageBuffer else { return }
        lastInferenceTime = capturedAt

        let hostTime = HostClock.seconds(ofPictureAt: sampleBuffer.presentationTimeStamp, on: session.synchronizationClock)
        let frameSize = CVImageBufferGetDisplaySize(imageBuffer)
        let aspectRatio = frameSize.width / frameSize.height
        do {
            let hand = try detector.detectHand(in: sampleBuffer)
            if isDetectionFailing {
                isDetectionFailing = false
                errors.yield(nil)
            }
            let frame = hand.flatMap {
                frameBuilder.makeFrame(from: $0, aspectRatio: aspectRatio, capturedAt: capturedAt)
            }
            pictures.yield(CameraPicture(
                reading: frame.map(HandReading.hand) ?? .noHand(at: capturedAt),
                hostTime: hostTime,
                unsmoothed: hand.map { LandmarkNormalizer.frameSpace(fromVision: $0.visionLandmarks, aspectRatio: aspectRatio) }
            ))
        } catch {
            pictures.yield(CameraPicture(reading: .noHand(at: capturedAt), hostTime: hostTime, unsmoothed: nil))
            isDetectionFailing = true
            errors.yield(.handDetectionFailed(reason: error.localizedDescription))
        }
    }

    /// When the camera took the frame. Frames are delivered about 80 ms later and up to 10 ms early or
    /// late, which would distort every speed measured from them.
    static func captureTime(of sampleBuffer: CMSampleBuffer) -> Date {
        let ageSeconds = (CMClockGetHostTimeClock().time - sampleBuffer.presentationTimeStamp).seconds
        return Date.now.addingTimeInterval(-ageSeconds)
    }

    private func isInferenceDue(at time: Date) -> Bool {
        guard let lastInferenceTime else { return true }
        let elapsedSeconds = time.timeIntervalSince(lastInferenceTime)
        // A negative value means the system clock was set back; waiting for it to catch up would stall tracking.
        return elapsedSeconds < 0 || elapsedSeconds >= 1.0 / inferenceFramesPerSecond - Self.schedulingToleranceSeconds
    }
}
