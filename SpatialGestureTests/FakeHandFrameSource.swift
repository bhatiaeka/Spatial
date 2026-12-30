actor FakeHandFrameSource: HandFrameSource {
    nonisolated let pictures: AsyncStream<CameraPicture>
    nonisolated let picturesContinuation: AsyncStream<CameraPicture>.Continuation
    nonisolated let errors: AsyncStream<CaptureError?>
    nonisolated let errorsContinuation: AsyncStream<CaptureError?>.Continuation

    private(set) var isRunning = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private(set) var framesPerSecond = 0.0
    private var startError: CaptureError?

    init() {
        (pictures, picturesContinuation) = AsyncStream.makeStream()
        (errors, errorsContinuation) = AsyncStream.makeStream()
    }

    func setStartError(_ error: CaptureError?) {
        startError = error
    }

    func start() throws(CaptureError) {
        if let startError { throw startError }
        startCount += 1
        isRunning = true
    }

    func stop() {
        stopCount += 1
        isRunning = false
    }

    func stopUnexpectedly() {
        isRunning = false
    }

    func setInferenceRate(framesPerSecond: Double) {
        self.framesPerSecond = framesPerSecond
    }
}
