import Foundation
import Observation

/// Connects the camera, engine and system monitors, and publishes what the menu bar shows.
@MainActor
@Observable
final class AppModel {
    private static let trackingEnabledKey = "isTrackingEnabled"
    private static let hudVisibleKey = "isHUDVisible"
    private static let periodicCheckInterval = Duration.seconds(2)

    private(set) var engineState: EngineState = .pausedByUser
    private(set) var frontmostApp: FrontmostApp?
    private(set) var grantedPermissions: Set<Permission> = []

    var isTrackingEnabled: Bool {
        didSet {
            settings.set(isTrackingEnabled, forKey: Self.trackingEnabledKey)
            trackingChangesContinuation.yield(isTrackingEnabled)
        }
    }

    var isHUDVisible: Bool {
        didSet {
            settings.set(isHUDVisible, forKey: Self.hudVisibleKey)
            hud.setVisible(isHUDVisible)
        }
    }

    var statusLine: String {
        if let captureError = capture.error { return captureError.message }
        guard let frontmostApp else { return engineState.title }
        return "\(engineState.title) • \(frontmostApp.name)"
    }

    var menuBarSymbolName: String {
        capture.error == nil ? engineState.menuBarSymbolName : "exclamationmark.triangle"
    }

    private let engine: GestureEngine
    private let handFrameSource: any HandFrameSource
    private let capture: CaptureController
    private let typingMonitor: any TypingMonitoring
    private let interruptionMonitor: any CaptureInterruptionMonitoring
    private let frontmostAppMonitor: any FrontmostAppMonitoring
    private let permissions: any PermissionChecking
    private let hud: any HUDPresenting
    private let settings: UserDefaults
    /// A stream rather than one task per change, so quick toggles reach the engine in order.
    private let trackingChanges: AsyncStream<Bool>
    private let trackingChangesContinuation: AsyncStream<Bool>.Continuation
    private let hudReadings: AsyncStream<HandReading>
    private let hudReadingsContinuation: AsyncStream<HandReading>.Continuation

    init(
        engine: GestureEngine,
        handFrameSource: any HandFrameSource,
        capture: CaptureController,
        typingMonitor: any TypingMonitoring,
        interruptionMonitor: any CaptureInterruptionMonitoring,
        frontmostAppMonitor: any FrontmostAppMonitoring,
        permissions: any PermissionChecking,
        hud: any HUDPresenting,
        settings: UserDefaults
    ) {
        self.engine = engine
        self.handFrameSource = handFrameSource
        self.capture = capture
        self.typingMonitor = typingMonitor
        self.interruptionMonitor = interruptionMonitor
        self.frontmostAppMonitor = frontmostAppMonitor
        self.permissions = permissions
        self.hud = hud
        self.settings = settings
        settings.register(defaults: [Self.trackingEnabledKey: true, Self.hudVisibleKey: true])
        isTrackingEnabled = settings.bool(forKey: Self.trackingEnabledKey)
        isHUDVisible = settings.bool(forKey: Self.hudVisibleKey)
        (trackingChanges, trackingChangesContinuation) = AsyncStream.makeStream()
        (hudReadings, hudReadingsContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func start() {
        Task { await followEngineStates() }
        Task { await followFrontmostApp() }
        Task { await checkPeriodically() }
        Task { [handFrameSource, engine, hudReadingsContinuation] in
            await Self.feedReadings(from: handFrameSource, to: engine, andHUD: hudReadingsContinuation)
        }
        Task { [hudReadings, hud] in
            for await reading in hudReadings { hud.show(reading) }
        }
        Task { [engine, typingMonitor] in
            for await time in typingMonitor.keystrokes { await engine.handle(.keystroke(at: time)) }
        }
        Task { [engine, interruptionMonitor] in
            for await isInterrupted in interruptionMonitor.isInterrupted {
                await engine.handle(isInterrupted ? .interruptionBegan : .interruptionEnded(at: .now))
            }
        }
        Task { [engine, trackingChanges] in
            for await isEnabled in trackingChanges {
                await engine.handle(isEnabled ? .trackingEnabled(at: .now) : .trackingDisabled)
            }
        }
        capture.start()
        trackingChangesContinuation.yield(isTrackingEnabled)
        hud.setVisible(isHUDVisible)
    }

    func openSettings(for permission: Permission) {
        permissions.openSettings(for: permission)
    }

    /// Runs off the main actor so gesture decisions never wait for the UI.
    @concurrent
    private static func feedReadings(
        from source: any HandFrameSource,
        to engine: GestureEngine,
        andHUD hudReadings: AsyncStream<HandReading>.Continuation
    ) async {
        for await reading in source.readings {
            await engine.handle(.handReading(reading))
            hudReadings.yield(reading)
        }
    }

    private func followEngineStates() async {
        for await state in engine.states {
            engineState = state
            hud.show(state)
            capture.follow(state)
        }
    }

    private func followFrontmostApp() async {
        for await app in frontmostAppMonitor.frontmostApps {
            frontmostApp = app
            hud.follow(app)
        }
    }

    /// macOS sends no notification when permissions change, and not always when the camera stops.
    private func checkPeriodically() async {
        if !permissions.isGranted(.accessibility) {
            permissions.requestAccessibility()
        }
        while !Task.isCancelled {
            let granted = Set(Permission.allCases.filter(permissions.isGranted))
            if granted.contains(.accessibility), !grantedPermissions.contains(.accessibility) {
                typingMonitor.start()
            }
            if granted != grantedPermissions {
                grantedPermissions = granted
            }
            capture.restartIfStopped()
            try? await Task.sleep(for: Self.periodicCheckInterval)
        }
    }
}
