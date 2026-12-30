import Foundation
import Observation

/// Connects the camera, engine and system monitors, and publishes what the menu bar shows.
@MainActor
@Observable
final class AppModel {
    private static let trackingEnabledKey = "isTrackingEnabled"
    private static let hudVisibleKey = "isHUDVisible"
    /// Named when there was only scrolling. Another name would lose the user's choice.
    private static let codingAppGesturesEnabledKey = "isCodingAppScrollingEnabled"
    private static let periodicCheckInterval = Duration.seconds(2)

    private(set) var engineState: EngineState = .pausedByUser
    private(set) var frontmostApp: FrontmostApp?
    private(set) var grantedPermissions: Set<Permission> = []
    private(set) var pointingProblem: PointingProblem?

    var isTrackingEnabled: Bool {
        didSet {
            settings.set(isTrackingEnabled, forKey: Self.trackingEnabledKey)
            sendTrackingChange()
            watchRealPointer()
        }
    }

    var isHUDVisible: Bool {
        didSet {
            settings.set(isHUDVisible, forKey: Self.hudVisibleKey)
            hud.setVisible(isHUDVisible)
        }
    }

    var areCodingAppGesturesEnabled: Bool {
        didSet {
            settings.set(areCodingAppGesturesEnabled, forKey: Self.codingAppGesturesEnabledKey)
            clicker.setCodingAppsAllowed(areCodingAppGesturesEnabled)
            sendAppContext()
        }
    }

    var statusLine: String {
        if let captureError = capture.error { return captureError.message }
        let title = engineState.title(isScrollPaused: areGesturesPaused)
        guard let frontmostApp else { return title }
        return "\(title) • \(frontmostApp.name)"
    }

    private var areGesturesPaused: Bool {
        guard let frontmostApp else { return false }
        return frontmostApp.isCodingApp && !areCodingAppGesturesEnabled
    }

    var menuBarSymbolName: String {
        capture.error == nil ? engineState.menuBarSymbolName : "exclamationmark.triangle"
    }

    private let engine: GestureEngine
    private let handFrameSource: any HandFrameSource
    private let capture: CaptureController
    private let typingMonitor: any TypingMonitoring
    private let realPointerMonitor: any RealPointerMonitoring
    private let cursor: any CursorMoving
    private let clicker: TapClicker
    private let interruptionMonitor: any CaptureInterruptionMonitoring
    private let frontmostAppMonitor: any FrontmostAppMonitoring
    private let permissions: any PermissionChecking
    private let hud: any HUDPresenting
    private let settings: UserDefaults
    /// Changes from the menu and the frontmost app. A stream rather than one task per change, so quick
    /// changes reach the engine in order.
    private let engineEvents: AsyncStream<EngineEvent>
    private let engineEventsContinuation: AsyncStream<EngineEvent>.Continuation
    private let hudReadings: AsyncStream<HandReading>
    private let hudReadingsContinuation: AsyncStream<HandReading>.Continuation

    init(
        engine: GestureEngine,
        handFrameSource: any HandFrameSource,
        capture: CaptureController,
        typingMonitor: any TypingMonitoring,
        realPointerMonitor: any RealPointerMonitoring,
        cursor: any CursorMoving,
        clicker: TapClicker,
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
        self.realPointerMonitor = realPointerMonitor
        self.cursor = cursor
        self.clicker = clicker
        self.interruptionMonitor = interruptionMonitor
        self.frontmostAppMonitor = frontmostAppMonitor
        self.permissions = permissions
        self.hud = hud
        self.settings = settings
        settings.register(defaults: [
            Self.trackingEnabledKey: true,
            Self.hudVisibleKey: true,
            Self.codingAppGesturesEnabledKey: false
        ])
        isTrackingEnabled = settings.bool(forKey: Self.trackingEnabledKey)
        isHUDVisible = settings.bool(forKey: Self.hudVisibleKey)
        areCodingAppGesturesEnabled = settings.bool(forKey: Self.codingAppGesturesEnabledKey)
        (engineEvents, engineEventsContinuation) = AsyncStream.makeStream()
        (hudReadings, hudReadingsContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        clicker.setCodingAppsAllowed(areCodingAppGesturesEnabled)
    }

    func start() {
        Task { await followEngineStates() }
        Task { await followFrontmostApp() }
        Task { await checkPeriodically() }
        Task { [handFrameSource, engine, clicker, hudReadingsContinuation] in
            await Self.feedPictures(from: handFrameSource, to: engine, clicker, andHUD: hudReadingsContinuation)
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
        Task { [engine, engineEvents] in
            for await event in engineEvents { await engine.handle(event) }
        }
        capture.start()
        sendTrackingChange()
        hud.setVisible(isHUDVisible)
    }

    func openSettings(for permission: Permission) {
        permissions.openSettings(for: permission)
    }

    /// Runs off the main actor so gesture decisions never wait for the UI.
    @concurrent
    private static func feedPictures(
        from source: any HandFrameSource,
        to engine: GestureEngine,
        _ clicker: TapClicker,
        andHUD hudReadings: AsyncStream<HandReading>.Continuation
    ) async {
        for await picture in source.pictures {
            let activeGesture = await engine.handle(picture)
            hudReadings.yield(picture.reading)
            await clicker.watch(picture, activeGesture: activeGesture)
        }
    }

    private func sendTrackingChange() {
        engineEventsContinuation.yield(isTrackingEnabled ? .trackingEnabled(at: .now) : .trackingDisabled)
    }

    private func sendAppContext() {
        engineEventsContinuation.yield(.appContextChanged(areGesturesPaused: areGesturesPaused))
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
            sendAppContext()
            hud.follow(app)
        }
    }

    /// Turning tracking off and on also starts it again after macOS turned it off (T4).
    private func watchRealPointer() {
        if isTrackingEnabled, grantedPermissions.contains(.accessibility) {
            realPointerMonitor.start()
        } else {
            realPointerMonitor.stop()
        }
        updatePointingProblem()
    }

    private func updatePointingProblem() {
        let problem: PointingProblem? = switch realPointerMonitor.state(atHostTime: HostClock.now) {
        case .unavailable(.notPermitted): .trackpadHidden
        case .unavailable(.turnedOffBySystem): .trackpadWatchTurnedOff
        // The menu shows both causes already: tracking is off, or Accessibility is not allowed.
        case .unavailable(.notWatching): nil
        case .free, .inUse:
            if cursor.isBlocked { .movementBlocked } else if clicker.hasLatestClickFailed { .clickFailed } else { nil }
        }
        if problem != pointingProblem {
            pointingProblem = problem
        }
    }

    /// macOS sends no notification when permissions change, and not always when the camera stops.
    private func checkPeriodically() async {
        if !permissions.isGranted(.accessibility) {
            permissions.requestAccessibility()
        }
        while !Task.isCancelled {
            let granted = Set(Permission.allCases.filter(permissions.isGranted))
            let hasAccessibilityChanged = granted.contains(.accessibility) != grantedPermissions.contains(.accessibility)
            if hasAccessibilityChanged, granted.contains(.accessibility) {
                typingMonitor.start()
            }
            if granted != grantedPermissions {
                grantedPermissions = granted
            }
            // Whether macOS shows the trackpad is not one of the permissions above.
            if hasAccessibilityChanged || pointingProblem == .trackpadHidden {
                watchRealPointer()
            }
            updatePointingProblem()
            capture.restartIfStopped()
            try? await Task.sleep(for: Self.periodicCheckInterval)
        }
    }
}
