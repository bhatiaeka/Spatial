import Foundation
import Testing

/// What a pinch does to the page, and everything that stops it. Readings arrive every 10 ms.
struct ZoomEngineTests {
    private static let zooming = EngineState.activeContinuous(.zoom)

    private let scrolls = ScrollRecorder()
    private let zooms = ZoomRecorder()
    private let engine: GestureEngine

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: scrolls, pageZoomer: zooms)
    }

    @Test func aPinchZoomsAndDoesNotScroll() async {
        await startZooming()
        await pinch(at: 2, from: 0.51, to: 0.7)

        #expect(await engine.state == Self.zooming)
        #expect(zooms.totalFactor > 1.5)
        #expect(scrolls.totalPixels == 0)
    }

    @Test func losingTheHandEndsTheZoom() async {
        await startZooming()
        await loseHand(from: 0.51, to: 0.99)
        #expect(await engine.state == Self.zooming)

        await loseHand(from: 1.00, to: 1.01)
        #expect(await engine.state == .idle)
    }

    @Test func relaxingTheHandLeavesItArmed() async {
        await startZooming()
        await show(openHand, from: 0.51, to: 1.11)

        #expect(await engine.state == .armed)
    }

    @Test(arguments: [
        (EngineEvent.keystroke(at: testStart.addingTimeInterval(0.51)), EngineState.suppressedByTyping(until: testStart.addingTimeInterval(2.01))),
        (.trackingDisabled, .pausedByUser),
        (.interruptionBegan, .interrupted),
        (.appContextChanged(arePageGesturesPaused: false), .armed),
        (.appContextChanged(arePageGesturesPaused: true), .armed)
    ])
    func everythingThatStopsAScrollStopsAZoomAtOnce(event: EngineEvent, expected: EngineState) async {
        await startZooming()
        await engine.handle(event)
        #expect(zooms.stopCount == 1)
        #expect(await engine.state == expected)

        await pinch(at: 2, from: 0.52, to: 0.6)
        #expect(zooms.totalFactor == 1)
    }

    @Test(arguments: [0.02, 0.06, 0.15])
    func fasterStrokesGlideFurtherUpToALimit(secondsPerFrame: Double) async {
        await startZooming()
        await spread(at: 0.55, secondsPerFrame: secondsPerFrame)
        let speed = 0.5 / secondsPerFrame
        let config = ZoomConfig()

        let expectedGlide = min(speed * speed / config.evenGlideStrokeSpeed, config.maxGlideSpeed)
        #expect(abs(zooms.fastestGlide - expectedGlide * config.logFactorPerHandLength) < 0.01)
    }

    @Test func repeatedStrokesGlideFurther() async {
        await startZooming()
        var earlierGlide = 0.0
        for stroke in 0..<3 {
            await spread(at: 0.55 + Double(stroke) * 0.6, secondsPerFrame: 0.05)
            #expect(zooms.fastestGlide > earlierGlide)
            earlierGlide = zooms.fastestGlide
            await pinch(at: 0.1, from: 0.9 + Double(stroke) * 0.6, to: 1.1 + Double(stroke) * 0.6)
        }
    }

    @Test func aPinchDoesNothingWhileACodingAppIsInFront() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await engine.handle(.appContextChanged(arePageGesturesPaused: true))
        await pinch(at: 0.1, from: 0, to: 0.5)
        await pinch(at: 2, from: 0.51, to: 1)

        #expect(await engine.state == .armed)
        #expect(zooms.totalFactor == 1)
    }

    private func startZooming() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await pinch(at: 0.1, from: 0, to: 0.5)
        #expect(await engine.state == Self.zooming)
    }

    /// Moves half a hand length per camera frame.
    private func spread(at start: TimeInterval, secondsPerFrame: TimeInterval) async {
        for frame in 0...4 {
            let seconds = start + Double(frame) * secondsPerFrame
            let distance = 0.1 + Double(frame) * 0.5
            await engine.handle(.handReading(.hand(makePinchFrame(at: seconds, fingertipDistance: distance))))
        }
    }

    private func loseHand(from start: TimeInterval, to end: TimeInterval) async {
        for step in 0...Int(((end - start) * 100).rounded()) {
            await engine.handle(.handReading(.noHand(at: time(start + Double(step) * 0.01))))
        }
    }

    private func pinch(at fingertipDistance: Double, from start: TimeInterval, to end: TimeInterval) async {
        await showFrames(from: start, to: end) { makePinchFrame(at: $0, fingertipDistance: fingertipDistance) }
    }

    private func show(_ fingerRatios: FingerRatios, from start: TimeInterval, to end: TimeInterval) async {
        await showFrames(from: start, to: end) { makeHandFrame(at: $0, fingerRatios: fingerRatios) }
    }

    private func showFrames(
        from start: TimeInterval,
        to end: TimeInterval,
        makeFrame: (TimeInterval) -> HandFrame
    ) async {
        for step in 0...Int(((end - start) * 100).rounded()) {
            await engine.handle(.handReading(.hand(makeFrame(start + Double(step) * 0.01))))
        }
    }

    private func time(_ secondsFromStart: TimeInterval) -> Date {
        testStart.addingTimeInterval(secondsFromStart)
    }
}
