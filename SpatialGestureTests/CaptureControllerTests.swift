import Testing

@MainActor
struct CaptureControllerTests {
    private let source = FakeHandFrameSource()

    @Test func cameraRunsOnlyWhileTheEngineNeedsIt() async {
        let controller = makeController()

        controller.follow(.idle)
        #expect(await eventually { await source.isRunning })
        #expect(await source.framesPerSecond == 15)

        controller.follow(.armed)
        #expect(await eventually { await source.framesPerSecond == 30 })

        controller.follow(.interrupted)
        #expect(await eventually { await !source.isRunning })

        controller.follow(.idle)
        #expect(await eventually { await source.isRunning })

        controller.follow(.pausedByUser)
        #expect(await eventually { await !source.isRunning })
    }

    @Test func turningTrackingOffDuringThePermissionPromptNeverStartsTheCamera() async {
        let prompt = FakePermissionPrompt()
        let controller = makeController(requestCameraAccess: prompt.waitForAnswer)

        controller.follow(.idle)
        #expect(await eventually { prompt.isWaiting })
        controller.follow(.pausedByUser)
        prompt.answer(true)

        #expect(await eventually { await source.stopCount == 1 })
        #expect(await source.startCount == 0)
    }

    @Test func deniedAccessIsReportedAndRetried() async {
        let prompt = FakePermissionPrompt()
        let controller = makeController(requestCameraAccess: prompt.waitForAnswer)

        controller.follow(.idle)
        #expect(await eventually { prompt.isWaiting })
        prompt.answer(false)
        #expect(await eventually { controller.error == .cameraAccessDenied })

        controller.restartIfStopped()
        #expect(await eventually { prompt.isWaiting })
        prompt.answer(true)
        #expect(await eventually { await source.isRunning })
        #expect(await eventually { controller.error == nil })
    }

    @Test func aCameraThatFailsIsReportedAndRetried() async {
        let failure = CaptureError.cameraUnavailable(reason: "busy")
        let controller = makeController()
        await source.setStartError(failure)

        controller.follow(.idle)
        #expect(await eventually { controller.error == failure })

        await source.setStartError(nil)
        controller.restartIfStopped()
        #expect(await eventually { await source.isRunning })
        #expect(await eventually { controller.error == nil })
    }

    @Test func aCameraThatStopsByItselfRestartsWhateverErrorIsShown() async {
        let controller = makeController()
        controller.follow(.idle)
        #expect(await eventually { await source.isRunning })
        source.errorsContinuation.yield(.handDetectionFailed(reason: "test"))
        #expect(await eventually { controller.error != nil })

        await source.stopUnexpectedly()
        controller.restartIfStopped()

        #expect(await eventually { await source.isRunning })
    }

    @Test func detectionErrorsLastUntilDetectionRecovers() async {
        let failure = CaptureError.handDetectionFailed(reason: "test")
        let controller = makeController()
        controller.follow(.idle)
        #expect(await eventually { await source.isRunning })

        source.errorsContinuation.yield(failure)
        #expect(await eventually { controller.error == failure })
        controller.follow(.armed)
        #expect(await eventually { await source.startCount == 2 })
        #expect(controller.error == failure)

        source.errorsContinuation.yield(nil)
        #expect(await eventually { controller.error == nil })
    }

    private func makeController(
        requestCameraAccess: @escaping @MainActor () async -> Bool = { true }
    ) -> CaptureController {
        let controller = CaptureController(
            config: GestureConfig(),
            source: source,
            requestCameraAccess: requestCameraAccess
        )
        controller.start()
        return controller
    }

    /// Waits up to two seconds for work the controller does in the background.
    private func eventually(_ condition: () async -> Bool) async -> Bool {
        for _ in 0..<400 {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return false
    }
}

@MainActor
private final class FakePermissionPrompt {
    private var pendingAnswer: CheckedContinuation<Bool, Never>?

    var isWaiting: Bool { pendingAnswer != nil }

    func waitForAnswer() async -> Bool {
        await withCheckedContinuation { pendingAnswer = $0 }
    }

    func answer(_ isAllowed: Bool) {
        pendingAnswer?.resume(returning: isAllowed)
        pendingAnswer = nil
    }
}

private actor FakeHandFrameSource: HandFrameSource {
    nonisolated let readings = AsyncStream<HandReading> { _ in }
    nonisolated let errors: AsyncStream<CaptureError?>
    nonisolated let errorsContinuation: AsyncStream<CaptureError?>.Continuation

    private(set) var isRunning = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private(set) var framesPerSecond = 0.0
    private var startError: CaptureError?

    init() {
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
