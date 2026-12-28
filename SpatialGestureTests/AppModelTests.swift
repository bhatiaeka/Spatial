import Foundation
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
        model.isCodingAppScrollingEnabled = true
        #expect(await eventually { recorder.stopCount == stopCount + 1 })
        #expect(await eventually { model.statusLine == "Armed • Xcode" })
        #expect(await stateAfterHoldingThePose(from: 1) == .activeContinuous(.verticalScroll))
    }

    @Test func leavingACodingAppResumesScrolling() async {
        let model = makeModel()
        model.start()
        #expect(await eventually { model.engineState == .idle })

        await bringToFront(Self.xcode)
        await bringToFront(Self.safari)
        #expect(model.statusLine == "Idle • Safari")
        #expect(await stateAfterHoldingThePose(from: 0) == .activeContinuous(.verticalScroll))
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
        #expect(!model.isCodingAppScrollingEnabled)
        model.isCodingAppScrollingEnabled = true

        #expect(makeModel().isCodingAppScrollingEnabled)
    }

    private func makeModel() -> AppModel {
        let source = FakeHandFrameSource()
        return AppModel(
            engine: engine,
            handFrameSource: source,
            capture: CaptureController(config: GestureConfig(), source: source, requestCameraAccess: { true }),
            typingMonitor: SilentTypingMonitor(),
            interruptionMonitor: SilentInterruptionMonitor(),
            frontmostAppMonitor: frontmostAppMonitor,
            permissions: GrantedPermissions(),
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

private struct SilentTypingMonitor: TypingMonitoring {
    let keystrokes = AsyncStream<Date> { _ in }
    func start() {}
}

private struct SilentInterruptionMonitor: CaptureInterruptionMonitoring {
    let isInterrupted = AsyncStream<Bool> { _ in }
}

private struct GrantedPermissions: PermissionChecking {
    func isGranted(_ permission: Permission) -> Bool { true }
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
