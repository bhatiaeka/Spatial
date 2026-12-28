import Foundation
import Testing

/// Readings arrive every 10 ms.
struct CodingAppPauseTests {
    private static let scrolling = EngineState.activeContinuous(.verticalScroll)

    private let recorder = ScrollRecorder()
    private let engine: GestureEngine

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: recorder, pageZoomer: ZoomRecorder())
    }

    @Test(arguments: [
        ("com.apple.dt.Xcode", true),
        ("com.microsoft.VSCode", true),
        ("com.todesktop.230313mzl4w4u92", true),
        ("com.apple.Terminal", true),
        ("com.googlecode.iterm2", true),
        ("com.apple.Safari", false),
        (nil, false)
    ] as [(String?, Bool)])
    func onlyTheListedAppsAreCodingApps(bundleIdentifier: String?, expected: Bool) {
        let app = FrontmostApp(name: "App", bundleIdentifier: bundleIdentifier, processIdentifier: 1)

        #expect(app.isCodingApp == expected)
    }

    @Test(arguments: [true, false])
    func changingTheAppStopsAScrollAndItsGlideAtOnce(isNextAppPaused: Bool) async {
        await startScrolling()
        await engine.handle(.appContextChanged(arePageGesturesPaused: isNextAppPaused))

        #expect(await engine.state == .armed)
        #expect(recorder.stopCount == 1)
    }

    @Test func thePoseDoesNothingWhileScrollingIsPaused() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await engine.handle(.appContextChanged(arePageGesturesPaused: true))
        await holdPose(from: 0, to: 2)

        #expect(await engine.state == .armed)
        #expect(recorder.totalPixels == 0)
    }

    @Test(arguments: [true, false])
    func afterAnAppChangeThePoseMustBeHeldAgain(wasPaused: Bool) async {
        await startScrolling()
        await engine.handle(.appContextChanged(arePageGesturesPaused: wasPaused))
        await holdPose(from: 0.51, to: 0.80)
        await engine.handle(.appContextChanged(arePageGesturesPaused: false))

        await holdPose(from: 0.81, to: 0.95)
        #expect(await engine.state == .armed)
        await holdPose(from: 0.96, to: 0.97)
        #expect(await engine.state == Self.scrolling)
    }

    /// Switching apps must not turn the camera back on or hide why tracking is off.
    @Test(arguments: [
        (EngineEvent.trackingDisabled, EngineState.pausedByUser),
        (.interruptionBegan, .interrupted),
        (.keystroke(at: testStart), .suppressedByTyping(until: testStart.addingTimeInterval(1.5)))
    ])
    func changingTheAppWhileTrackingIsOffOnlySetsThePause(event: EngineEvent, expected: EngineState) async {
        await engine.handle(.trackingEnabled(at: testStart))
        await engine.handle(event)
        await engine.handle(.appContextChanged(arePageGesturesPaused: true))
        #expect(await engine.state == expected)

        await engine.handle(.interruptionEnded(at: testStart.addingTimeInterval(2)))
        await engine.handle(.trackingEnabled(at: testStart.addingTimeInterval(2)))
        await holdPose(from: 2, to: 3)
        #expect(await engine.state == .armed)
    }

    @Test func thePauseOutlastsAnInterruption() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await engine.handle(.appContextChanged(arePageGesturesPaused: true))
        await engine.handle(.interruptionBegan)
        await engine.handle(.interruptionEnded(at: testStart))
        await holdPose(from: 0, to: 1)

        #expect(await engine.state == .armed)
    }

    @Test func thePauseOutlastsTypingAndTurningTrackingOff() async {
        await engine.handle(.appContextChanged(arePageGesturesPaused: true))
        await engine.handle(.trackingEnabled(at: testStart))
        await engine.handle(.keystroke(at: testStart))
        await engine.handle(.trackingDisabled)
        await engine.handle(.trackingEnabled(at: testStart.addingTimeInterval(2)))
        await holdPose(from: 2, to: 3)

        #expect(await engine.state == .armed)
    }

    @Test(arguments: [
        (EngineState.idle, "Scroll Paused"),
        (.armed, "Scroll Paused"),
        (.suppressedByTyping(until: testStart), "Typing Paused"),
        (.interrupted, "Interrupted"),
        (.pausedByUser, "Disabled")
    ])
    func theMenuShowsThePauseUnlessSomethingElseStopsTracking(state: EngineState, expected: String) {
        #expect(state.title(isScrollPaused: true) == expected)
        #expect(state.title(isScrollPaused: false) == state.title)
    }

    private func startScrolling() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await holdPose(from: 0, to: 0.5)
        #expect(await engine.state == Self.scrolling)
    }

    private func holdPose(from start: TimeInterval, to end: TimeInterval) async {
        for step in 0...Int(((end - start) * 100).rounded()) {
            let frame = makeHandFrame(at: start + Double(step) * 0.01, fingerRatios: twoFingerPose)
            await engine.handle(.handReading(.hand(frame)))
        }
    }
}
