import AVFoundation

/// Owns the camera. The actor runs on the capture queue, so session changes and per-frame work
/// never overlap and never touch the main thread.
actor CameraCaptureSession: HandFrameSource {
    nonisolated let pictures: AsyncStream<CameraPicture>
    nonisolated let errors: AsyncStream<CaptureError?>
    nonisolated var unownedExecutor: UnownedSerialExecutor { captureQueue.asUnownedSerialExecutor() }

    private let captureQueue = DispatchSerialQueue(label: "com.spatialgesture.capture", qos: .userInteractive)
    private let camera: AVCaptureDevice?
    private let session = AVCaptureSession()
    private let frameProcessor: CameraFrameProcessor
    private let errorsContinuation: AsyncStream<CaptureError?>.Continuation
    private var isConfigured = false
    /// macOS restarts an interrupted session by itself, even when tracking was paused in the meantime.
    private var isCaptureWanted = false

    init(camera: AVCaptureDevice?, config: GestureConfig) {
        self.camera = camera
        let (pictures, picturesContinuation) = AsyncStream<CameraPicture>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let (errors, errorsContinuation) = AsyncStream<CaptureError?>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.pictures = pictures
        self.errors = errors
        self.errorsContinuation = errorsContinuation
        frameProcessor = CameraFrameProcessor(
            config: config,
            session: session,
            pictures: picturesContinuation,
            errors: errorsContinuation
        )
    }

    /// Camera access must already be granted.
    func start() throws(CaptureError) {
        isCaptureWanted = true
        guard !session.isRunning else { return }
        guard let camera else { throw .noBuiltInCamera }
        if !isConfigured {
            try configure(with: camera)
            isConfigured = true
        }
        session.startRunning()
        guard session.isRunning else { throw .cameraUnavailable(reason: "The camera did not start.") }
    }

    func stop() {
        isCaptureWanted = false
        // A session macOS has interrupted is not running. Leaving it alone keeps its pending restart,
        // which is what triggers the notification that the interruption ended.
        guard session.isRunning else { return }
        session.stopRunning()
    }

    private func stopUnwantedRestart() {
        guard !isCaptureWanted else { return }
        session.stopRunning()
    }

    func setInferenceRate(framesPerSecond: Double) {
        frameProcessor.inferenceFramesPerSecond = framesPerSecond
    }

    private func configure(with camera: AVCaptureDevice) throws(CaptureError) {
        // Center Stage pans and zooms the image, which would look like hand movement.
        AVCaptureDevice.centerStageControlMode = .app
        AVCaptureDevice.isCenterStageEnabled = false

        let input: AVCaptureDeviceInput
        do {
            input = try AVCaptureDeviceInput(device: camera)
        } catch {
            throw .cameraUnavailable(reason: error.localizedDescription)
        }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        // The camera's native format. The output's default, 4:2:2, costs more CPU.
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        ]
        output.setSampleBufferDelegate(frameProcessor, queue: captureQueue)

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        guard session.canSetSessionPreset(.hd1280x720), session.canAddInput(input), session.canAddOutput(output) else {
            throw .cameraUnavailable(reason: "The camera does not support 720p video.")
        }
        session.sessionPreset = .hd1280x720
        session.addInput(input)
        session.addOutput(output)
        reportRuntimeErrors()
        watchForRestarts()
    }

    private func reportRuntimeErrors() {
        NotificationCenter.default.addObserver(
            forName: AVCaptureSession.runtimeErrorNotification,
            object: session,
            queue: nil
        ) { [errorsContinuation] notification in
            let error = notification.userInfo?[AVCaptureSessionErrorKey] as? NSError
            errorsContinuation.yield(.cameraUnavailable(
                reason: error?.localizedDescription ?? "The camera stopped unexpectedly."
            ))
        }
    }

    private func watchForRestarts() {
        NotificationCenter.default.addObserver(
            forName: AVCaptureSession.didStartRunningNotification,
            object: session,
            queue: nil
        ) { [weak self] _ in
            Task { await self?.stopUnwantedRestart() }
        }
    }
}
