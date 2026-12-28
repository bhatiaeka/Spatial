enum CaptureError: Error, Equatable, Sendable {
    case cameraAccessDenied
    case noBuiltInCamera
    case cameraUnavailable(reason: String)
    case handDetectionFailed(reason: String)
}

/// Produces hand readings from a camera. Capture is off until `start()` succeeds.
protocol HandFrameSource: Sendable {
    var readings: AsyncStream<HandReading> { get }
    /// Problems that appear after capture has started, and `nil` once hand detection works again.
    var errors: AsyncStream<CaptureError?> { get }

    func start() async throws(CaptureError)
    func stop() async
    func setInferenceRate(framesPerSecond: Double) async
}
