import Foundation
import Synchronization
import Testing

/// How the frontmost app and the menu toggles reach the engine and the menu bar.
@MainActor
struct AppModelTests {
    private static let safari = FrontmostApp(name: "Safari", bundleIdentifier: "com.apple.Safari", processIdentifier: 1)
    private static let xcode = FrontmostApp(name: "Xcode", bundleIdentifier: "com.apple.dt.Xcode", processIdentifier: 2)

    private let recorder = ScrollRecorder()
    private let engine: GestureEngine
    private let frontmostAppMonitor = FakeFrontmostAppMonitor()
    private let settings = InMemorySettings()
    private let trackpad = SimulatedTrackpad()
    private let cursor = BlockableCursor()
    private let source = FakeHandFrameSource()

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: recorder, pageZoomer: ZoomRecorder())
    }

    @Test func aCodingAppInFrontPausesScrollingUntilTheToggleIsOn() async {
        let model = makeModel()
        model.start()
        #expect(await eventually { model.engineState == .idle })

        await bringToFront(Self.xcode)
        #expect(model.statusLine == "Scroll Paused • Xcode")
        #expect(await stateAfterHoldingThePose(from: 0) == .armed)

        let stopCount = recorder.stopCount
        model.areCodingAppGesturesEnabled = true
        #expect(await eventually { recorder.stopCount == stopCount + 1 })
        #expect(await eventually { model.statusLine == "Armed • Xcode" })
        #expect(await stateAfterHoldingThePose(from: 1) == .activeContinuous(.scroll))
    }

    @Test func leavingACodingAppResumesScrolling() async {
        let model = makeModel()
        model.start()
        #expect(await eventually { model.engineState == .idle })

        await bringToFront(Self.xcode)
        await bringToFront(Self.safari)
        #expect(model.statusLine == "Idle • Safari")
        #expect(await stateAfterHoldingThePose(from: 0) == .activeContinuous(.scroll))
    }

    @Test func theTrackingToggleReachesTheEngine() async {
        let model = makeModel()
        model.start()
        #expect(await eventually { model.engineState == .idle })

        model.isTrackingEnabled = false
        #expect(await eventually { model.engineState == .pausedByUser })
        model.isTrackingEnabled = true
        #expect(await eventually { model.engineState == .idle })
    }

    @Test func theToggleIsOffAtFirstAndRemembered() {
        let model = makeModel()
        #expect(!model.areCodingAppGesturesEnabled)
        model.areCodingAppGesturesEnabled = true

        #expect(makeModel().areCodingAppGesturesEnabled)
    }

    /// The switch had another name when there was only scrolling.
    @Test func theChoiceForCodingAppsFromAnOlderVersionIsKept() {
        settings.set(true, forKey: "isCodingAppScrollingEnabled")

        #expect(makeModel().areCodingAppGesturesEnabled)
    }

    // MARK: The real trackpad

    /// T4: after macOS turned the watching off, tracking off and on must be enough.
    @Test func theTrackpadIsWatchedWhileTrackingIsOn() async {
        let model = makeModel()
        model.start()
        #expect(await eventually { trackpad.startCount == 1 })

        model.isTrackingEnabled = false
        #expect(trackpad.state(atHostTime: 0) == .unavailable(.notWatching))
        model.isTrackingEnabled = true
        #expect(trackpad.startCount == 2)
        #expect(trackpad.state(atHostTime: 0) != .unavailable(.notWatching))
    }

    /// Asking for the trackpad without access could make macOS show a prompt.
    @Test func theTrackpadIsNotWatchedWithoutAccessibility() async {
        let model = makeModel(granted: [.camera])
        model.start()
        #expect(await eventually { model.grantedPermissions == [.camera] })
        model.isTrackingEnabled = false
        model.isTrackingEnabled = true

        #expect(trackpad.startCount == 0)
        #expect(model.pointingProblem == nil)
    }

    @Test(arguments: [
        (PointerMonitorError.notPermitted, PointingProblem.trackpadHidden), (.turnedOffBySystem, .trackpadWatchTurnedOff)
    ])
    func theMenuSaysWhyTheTrackpadIsNotSeen(_ error: PointerMonitorError, _ problem: PointingProblem) async {
        trackpad.setErrorAfterStart(error)
        let model = makeModel()
        model.start()
        #expect(await eventually { model.pointingProblem == problem })

        model.isTrackingEnabled = false
        #expect(model.pointingProblem == nil)
    }

    /// Found by the regular check, which runs every two seconds.
    @Test func theMenuFollowsWhatHappensLater() async throws {
        trackpad.setErrorAfterStart(.notPermitted)
        let model = makeModel()
        model.start()
        #expect(await eventually { model.pointingProblem == .trackpadHidden })
        trackpad.setErrorAfterStart(nil)
        cursor.setBlocked(true)
        try await Task.sleep(for: .seconds(1))
        #expect(await eventually { model.pointingProblem == .movementBlocked })

        cursor.setBlocked(false)
        try await Task.sleep(for: .seconds(1))
        #expect(await eventually { model.pointingProblem == nil })
    }

    // MARK: Clicking

    /// The whole way from the camera to the click.
    @Test func aTapInACodingAppClicksOnlyWithTheToggleOn() async {
        let mac = SimulatedMac()
        mac.windows.setOwner(.codingApp)
        let model = makeModel(with: mac)
        model.start()
        #expect(await eventually { model.engineState == .idle })
        sendTap(from: mac)
        #expect(await eventually { mac.windows.questionCount == 1 })

        let stopCount = mac.scrolls.stopCount
        model.areCodingAppGesturesEnabled = true
        #expect(await eventually { mac.scrolls.stopCount == stopCount + 1 })
        sendTap(from: mac)
        #expect(await eventually { mac.clicks.releaseCount == 1 })
        #expect(mac.clicks.places.count == 1)
    }

    /// Found by the regular check, which runs every two seconds.
    @Test func theMenuSaysThatAClickFailed() async throws {
        let mac = SimulatedMac()
        mac.clicks.setBroken(true)
        settings.set(true, forKey: "isCodingAppScrollingEnabled")
        mac.windows.setOwner(.codingApp)
        let model = makeModel(with: mac)
        model.start()
        #expect(await eventually { model.engineState == .idle })
        sendTap(from: mac)
        #expect(await eventually { mac.clicker.hasLatestClickFailed })
        try await Task.sleep(for: .seconds(1))
        #expect(await eventually { model.pointingProblem == .clickFailed })
    }

    /// Points for long enough and taps.
    private func sendTap(from mac: SimulatedMac) {
        for picture in 0..<60 {
            // Closest in the fourth of the last seven pictures.
            let distance = picture < 53 ? 1 : 1 - 0.8 * sin(.pi * Double(picture - 52) / 8)
            source.picturesContinuation.yield(mac.picture(of: pointingHand.with { $0.thumb *= distance }))
            mac.pauseCamera(for: SimulatedMac.secondsPerPicture)
        }
    }

    private func makeModel(with mac: SimulatedMac) -> AppModel {
        makeModel(engine: mac.engine, cursor: mac.animator, clicker: mac.clicker)
    }

    private func makeModel(granted: Set<Permission> = Set(Permission.allCases)) -> AppModel {
        makeModel(engine: engine, cursor: cursor, clicker: SimulatedMac().clicker, granted: granted)
    }

    private func makeModel(
        engine: GestureEngine,
        cursor: any CursorMoving,
        clicker: TapClicker,
        granted: Set<Permission> = Set(Permission.allCases)
    ) -> AppModel {
        AppModel(
            engine: engine,
            handFrameSource: source,
            capture: CaptureController(config: GestureConfig(), source: source, requestCameraAccess: { true }),
            typingMonitor: SilentTypingMonitor(),
            realPointerMonitor: trackpad,
            cursor: cursor,
            clicker: clicker,
            interruptionMonitor: SilentInterruptionMonitor(),
            frontmostAppMonitor: frontmostAppMonitor,
            permissions: FixedPermissions(granted: granted),
            hud: HiddenHUD(),
            settings: settings
        )
    }

    /// Returns once the engine knows about the app. It stops the page on every app change.
    private func bringToFront(_ app: FrontmostApp) async {
        let stopCount = recorder.stopCount
        frontmostAppMonitor.continuation.yield(app)
        #expect(await eventually { recorder.stopCount == stopCount + 1 })
    }

    /// Holds the scroll pose for half a second.
    private func stateAfterHoldingThePose(from start: TimeInterval) async -> EngineState {
        for step in 0...50 {
            let frame = makeHandFrame(at: start + Double(step) * 0.01, fingerRatios: twoFingerPose)
            await engine.handle(.handReading(.hand(frame)))
        }
        return await engine.state
    }
}

@MainActor
private final class FakeFrontmostAppMonitor: FrontmostAppMonitoring {
    let frontmostApps: AsyncStream<FrontmostApp>
    let continuation: AsyncStream<FrontmostApp>.Continuation

    init() {
        (frontmostApps, continuation) = AsyncStream.makeStream()
    }
}

private final class BlockableCursor: CursorMoving {
    private let blocked = Mutex(false)
    var isBlocked: Bool { blocked.withLock { $0 } }

    func setBlocked(_ isBlocked: Bool) {
        blocked.withLock { $0 = isBlocked }
    }

    func begin() -> Bool { false }
    func follow(_ movement: SIMD2<Double>, hostTime: TimeInterval) -> Bool { false }
    func goBack(toHostTime: TimeInterval) {}
    func stop() {}
}

private struct SilentTypingMonitor: TypingMonitoring {
    let keystrokes = AsyncStream<Date> { _ in }
    func start() {}
}

private struct SilentInterruptionMonitor: CaptureInterruptionMonitoring {
    let isInterrupted = AsyncStream<Bool> { _ in }
}

private struct FixedPermissions: PermissionChecking {
    let granted: Set<Permission>
    func isGranted(_ permission: Permission) -> Bool { granted.contains(permission) }
    func requestCamera() async -> Bool { true }
    func requestAccessibility() {}
    func openSettings(for permission: Permission) {}
}

private struct HiddenHUD: HUDPresenting {
    func setVisible(_ isVisible: Bool) {}
    func follow(_ app: FrontmostApp) {}
    func show(_ state: EngineState) {}
    func show(_ reading: HandReading) {}
}
