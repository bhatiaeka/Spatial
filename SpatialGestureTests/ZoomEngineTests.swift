import Foundation
import Testing

/// Zooming next to scrolling, and everything that stops it. Readings arrive every 10 ms.
struct ZoomEngineTests {
    private static let scrolling = EngineState.activeContinuous(.verticalScroll)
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

    /// Fingers bent between two swipes can look like a pinch for a moment.
    @Test func aGlimpseOfThePinchDoesNotInterruptAScroll() async {
        await startScrolling()
        await pinch(at: 0.1, from: 0.51, to: 0.65)
        await pinch(at: 0.8, from: 0.66, to: 1.5)
        await pinch(at: 1.4, from: 1.51, to: 1.65)

        #expect(await engine.state == Self.scrolling)
        #expect(zooms.totalFactor == 1)
    }

    @Test func holdingAZoomStartTakesOverFromAScroll() async {
        await startScrolling()
        await pinch(at: 0.1, from: 0.51, to: 0.65)
        #expect(scrolls.stopCount == 0)
        await pinch(at: 0.1, from: 0.66, to: 0.67)
        #expect(await engine.state == Self.zooming)
        // The page must not glide on under the zoom.
        #expect(scrolls.stopCount == 1)

        await pinch(at: 2, from: 0.68, to: 0.8)
        #expect(zooms.totalFactor > 1.5)
    }

    @Test func theScrollPoseTakesOverFromAZoom() async {
        await startZooming()
        await show(twoFingerPose, from: 0.51, to: 0.65)
        #expect(await engine.state != Self.scrolling)

        await show(twoFingerPose, from: 0.66, to: 0.67)
        #expect(await engine.state == Self.scrolling)
    }

    @Test func losingTheHandEndsTheZoom() async {
        await startZooming()
        await engine.handle(.handReading(.noHand(at: time(0.69))))
        #expect(await engine.state == Self.zooming)

        await engine.handle(.handReading(.noHand(at: time(0.71))))
        #expect(await engine.state == .idle)
    }

    @Test func relaxingTheHandLeavesItArmed() async {
        await startZooming()
        await show(openHand, from: 0.51, to: 0.71)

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

    private func startScrolling() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await show(twoFingerPose, from: 0, to: 0.5)
        #expect(await engine.state == Self.scrolling)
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
