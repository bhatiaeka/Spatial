import Observation

/// Keeps the camera matching the engine state: on only while needed, at the rate the state calls for.
@MainActor
@Observable
final class CaptureController {
    private(set) var error: CaptureError?

    private let config: GestureConfig
    private let source: any HandFrameSource
    private let requestCameraAccess: @MainActor () async -> Bool
    private var engineState: EngineState = .pausedByUser
    /// One consumer applies every update in turn and reads the latest state each time, so a slow
    /// start can never finish after a newer stop.
    private let updates: AsyncStream<Void>
    private let updatesContinuation: AsyncStream<Void>.Continuation

    init(
        config: GestureConfig,
        source: any HandFrameSource,
        requestCameraAccess: @escaping @MainActor () async -> Bool
    ) {
        self.config = config
        self.source = source
        self.requestCameraAccess = requestCameraAccess
        (updates, updatesContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func start() {
        Task {
            for await _ in updates { await update() }
        }
        Task {
            for await sourceError in source.errors where sourceError != error { error = sourceError }
        }
    }

    func follow(_ state: EngineState) {
        engineState = state
        updatesContinuation.yield()
    }

    /// Call periodically: a session can stop, and a failed camera can work again, with no notification.
    func restartIfStopped() {
        guard engineState.isCameraNeeded else { return }
        updatesContinuation.yield()
    }

    private func update() async {
        guard engineState.isCameraNeeded else {
            await source.stop()
            error = nil
            return
        }
        guard await requestCameraAccess() else {
            error = .cameraAccessDenied
            return
        }
        // Tracking may have been turned off while macOS was asking. The update for that is already queued.
        guard engineState.isCameraNeeded else { return }
        await source.setInferenceRate(
            framesPerSecond: engineState == .idle
                ? config.idleInferenceFramesPerSecond
                : config.activeInferenceFramesPerSecond
        )
        do {
            try await source.start()
            clearStartError()
        } catch {
            showStartError(error)
        }
    }

    /// A reason already reported by the running session is more specific than a failed start's.
    private func showStartError(_ startError: CaptureError) {
        if case .cameraUnavailable = error, case .cameraUnavailable = startError { return }
        error = startError
    }

    /// A running camera says nothing about hand detection, whose errors the source clears itself.
    private func clearStartError() {
        if case .handDetectionFailed = error { return }
        error = nil
    }
}
