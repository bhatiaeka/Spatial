import AVFoundation
import AppKit

@MainActor
protocol CaptureInterruptionMonitoring {
    /// Emits when tracking must stop (`true`) and when every cause has cleared (`false`).
    var isInterrupted: AsyncStream<Bool> { get }
}

/// Watches for anything that should release the camera.
///
/// macOS lets apps share a camera, so a video call does not interrupt our session. Calls are detected
/// through `isInUseByAnotherApplication` instead.
@MainActor
final class CaptureInterruptionMonitor: CaptureInterruptionMonitoring {
    private enum Cause {
        case sessionInterrupted, displayAsleep, cameraSuspended, cameraInUseElsewhere
    }

    let isInterrupted: AsyncStream<Bool>
    private let isInterruptedContinuation: AsyncStream<Bool>.Continuation
    private let camera: AVCaptureDevice?
    private var activeCauses: Set<Cause> = []
    private var cameraObservations: [NSKeyValueObservation] = []

    init(camera: AVCaptureDevice?) {
        self.camera = camera
        (isInterrupted, isInterruptedContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))

        let sessionCenter = NotificationCenter.default
        track(.sessionInterrupted, isActive: true, on: AVCaptureSession.wasInterruptedNotification, from: sessionCenter)
        track(.sessionInterrupted, isActive: false, on: AVCaptureSession.interruptionEndedNotification, from: sessionCenter)
        // Stopping a session as it restarts may suppress the notification above.
        track(.sessionInterrupted, isActive: false, on: AVCaptureSession.didStartRunningNotification, from: sessionCenter)
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        track(.displayAsleep, isActive: true, on: NSWorkspace.screensDidSleepNotification, from: workspaceCenter)
        track(.displayAsleep, isActive: false, on: NSWorkspace.screensDidWakeNotification, from: workspaceCenter)

        if let camera {
            cameraObservations = [
                track(.cameraSuspended, on: \.isSuspended, of: camera),
                track(.cameraInUseElsewhere, on: \.isInUseByAnotherApplication, of: camera)
            ]
        }
    }

    private func track(_ cause: Cause, isActive: Bool, on name: Notification.Name, from center: NotificationCenter) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.set(cause, isActive: isActive) }
        }
    }

    private func track(
        _ cause: Cause,
        on property: KeyPath<AVCaptureDevice, Bool> & Sendable,
        of camera: AVCaptureDevice
    ) -> NSKeyValueObservation {
        camera.observe(property, options: .initial) { [weak self] _, _ in
            Task { @MainActor in self?.refresh(cause, from: property) }
        }
    }

    /// Reads the property now instead of using the callback's value, so callbacks that arrive out of
    /// order still end on the current one.
    private func refresh(_ cause: Cause, from property: KeyPath<AVCaptureDevice, Bool> & Sendable) {
        guard let camera else { return }
        set(cause, isActive: camera[keyPath: property])
    }

    private func set(_ cause: Cause, isActive: Bool) {
        let wasInterrupted = !activeCauses.isEmpty
        if isActive {
            activeCauses.insert(cause)
        } else {
            activeCauses.remove(cause)
        }
        guard wasInterrupted != !activeCauses.isEmpty else { return }
        isInterruptedContinuation.yield(!activeCauses.isEmpty)
    }
}
