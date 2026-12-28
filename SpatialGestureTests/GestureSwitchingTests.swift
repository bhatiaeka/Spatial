import Foundation
import Testing

/// Going back and forth between pinch zooming and two-finger scrolling, at 30 camera frames per second.
struct GestureSwitchingTests {
    private static let scrolling = EngineState.activeContinuous(.verticalScroll)
    private static let zooming = EngineState.activeContinuous(.zoom)

    private let scrolls = ScrollRecorder()
    private let zooms = ZoomRecorder()
    private let engine: GestureEngine
    private var frameCount = 0

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: scrolls, pageZoomer: zooms)
    }

    @Test mutating func onlyTheGestureInUseMovesThePage() async {
        await arm()
        for _ in 0..<3 {
            let zoomBefore = zooms.totalFactor
            await hold(twoFingerPose, frames: 8)
            await swipeDown()
            #expect(await engine.state == Self.scrolling)
            #expect(scrolls.totalPixels < 0)
            #expect(zooms.totalFactor == zoomBefore)

            scrolls.forgetMovements()
            await pinch(at: 0.1, frames: 8)
            await movePinch(from: 0.1, to: 2)
            #expect(await engine.state == Self.zooming)
            #expect(zooms.totalFactor > zoomBefore * 1.5)
            #expect(scrolls.totalPixels == 0)
        }
    }

    @Test mutating func aSwipeRightAfterAZoomScrolls() async {
        await startZooming()
        await hold(twoFingerPose, frames: 3)
        #expect(await engine.state == Self.scrolling)

        await swipeDown()
        #expect(scrolls.totalPixels < 0)
    }

    /// A quick user touches the fingertips for 0.13 s before spreading them.
    @Test mutating func aBriefTouchRightAfterAScrollZoomsIn() async {
        await startScrolling()
        await pinch(at: 0.1, frames: 5)
        await movePinch(from: 0.1, to: 2)
        #expect(zooms.totalFactor > 1.5)
        #expect(scrolls.totalPixels == 0)

        // Coming back must not count as starting apart.
        let zoomBefore = zooms.totalFactor
        await pinch(at: 2, frames: 6)
        await movePinch(from: 2, to: 0.1)
        #expect(abs(zooms.totalFactor - zoomBefore) < 1e-9)
    }

    @Test(arguments: [1, 2])
    mutating func aGlimpseOfTwoFingersDoesNotInterruptAZoom(frames: Int) async {
        await startZooming()
        await hold(twoFingerPose, frames: frames)
        #expect(await engine.state == Self.zooming)

        await movePinch(from: 0.1, to: 2)
        #expect(zooms.totalFactor > 1.5)
        #expect(zooms.stopCount == 0)
    }

    @Test mutating func onceAZoomHasEndedTwoFingersNeedTheFullHoldAgain() async {
        await startZooming()
        await hold(openHand, frames: 20)
        #expect(await engine.state == .armed)

        await hold(twoFingerPose, frames: 5)
        #expect(await engine.state == .armed)
        await hold(twoFingerPose, frames: 1)
        #expect(await engine.state == Self.scrolling)
    }

    /// Fingers bent between two swipes can look like a pinch for a moment.
    @Test mutating func aGlimpseOfThePinchDoesNotInterruptAScroll() async {
        await startScrolling()
        await pinch(at: 0.1, frames: 4)
        await pinch(at: 0.8, frames: 20)
        await pinch(at: 1.4, frames: 4)

        #expect(await engine.state == Self.scrolling)
        #expect(zooms.totalFactor == 1)
        #expect(scrolls.stopCount == 0)
    }

    /// Between two swipes, bent fingers can rest almost as close as touching ones.
    @Test mutating func aLooseTouchDoesNotInterruptAScroll() async {
        await startScrolling()
        await pinch(at: 0.25, frames: 18)
        #expect(await engine.state == Self.scrolling)

        await swipeDown()
        #expect(scrolls.totalPixels < 0)
        #expect(scrolls.stopCount == 0)
    }

    @Test mutating func aZoomStopsThePageFromGlidingOn() async {
        await startScrolling()
        await pinch(at: 0.1, frames: 6)

        #expect(await engine.state == Self.zooming)
        #expect(scrolls.stopCount == 1)
    }

    /// The page glides on for a moment after the hand is gone.
    @Test mutating func aZoomStopsTheGlideOfAScrollThatHasEnded() async {
        await startScrolling()
        await loseHand(frames: 12)
        #expect(await engine.state == .idle)
        await pinch(at: 0.1, frames: 12)
        #expect(await engine.state == Self.zooming)
        #expect(scrolls.stopCount == 0)

        await movePinch(from: 0.1, to: 2)
        #expect(scrolls.stopCount > 0)
    }

    @Test mutating func aScrollStopsThePageFromZoomingOn() async {
        await startZooming()
        await movePinch(from: 0.1, to: 2)
        #expect(zooms.stopCount == 0)
        await hold(twoFingerPose, frames: 3)

        #expect(await engine.state == Self.scrolling)
        #expect(zooms.stopCount == 1)
    }

    @Test mutating func afterAScrollTheStartDecidesTheZoomDirectionAnew() async {
        await startZooming()
        await movePinch(from: 0.1, to: 2)
        await hold(twoFingerPose, frames: 8)

        let zoomBefore = zooms.totalFactor
        await pinch(at: 2, frames: 8)
        await movePinch(from: 2, to: 0.1)
        #expect(zooms.totalFactor < zoomBefore)
    }

    /// The thumb and index finger spread as in a zoom before the middle finger shows that it is another pose. The
    /// distances are from a recording.
    @Test(arguments: [0, 5]) mutating func aFistThatOpensIntoTwoFingersDoesNotZoom(slowerByFrames: Int) async {
        await arm()
        await hold(fist, fingertipDistance: 0.4, frames: 5)
        await hold(touchingPinch, fingertipDistance: 0.26, frames: slowerByFrames)
        for distance in [0.26, 0.3, 0.3, 0.27, 0.2, 0.2, 0.19, 0.22, 0.26, 0.37] {
            await hold(touchingPinch, fingertipDistance: distance, frames: 1)
        }
        for distance in [0.49, 0.59, 0.58, 0.54] {
            await hold(spreadPinch, fingertipDistance: distance, frames: 1)
        }
        await hold(twoFingerPose, fingertipDistance: 0.5, frames: 6)

        #expect(zooms.totalFactor == 1)
        #expect(await engine.state == Self.scrolling)
    }

    /// The middle finger opens a little later than the index finger. The values are from a recording.
    @Test mutating func openingTwoFingersFromATouchDoesNotZoom() async {
        await startZooming()
        for (middleRatio, distance) in [(0.68, 0.31), (0.82, 0.39), (0.93, 0.43), (0.98, 0.48), (1.04, 0.55)] {
            let fingerRatios: FingerRatios = [.index: 1.3, .middle: middleRatio, .ring: 0.55, .little: 0.6]
            await hold(fingerRatios, fingertipDistance: distance, frames: 1)
        }
        await hold(twoFingerPose, fingertipDistance: 0.65, frames: 3)

        #expect(zooms.totalFactor == 1)
        #expect(await engine.state == Self.scrolling)
    }

    /// The fingertips of the closing hand touch in passing and then shake apart. The distances are from a recording.
    @Test mutating func droppingTheHandAfterAZoomDoesNotZoomFurther() async {
        await startZooming()
        await movePinch(from: 0.1, to: 2)
        let zoomBefore = zooms.totalFactor
        for distance in [0.48, 0.29, 0.37, 0.41, 0.41, 0.44, 0.42, 0.4, 0.46, 0.48, 0.45, 0.51, 0.49, 0.52] {
            await hold(fist, fingertipDistance: distance, frames: 1)
        }

        #expect(zooms.totalFactor == zoomBefore)
    }

    private mutating func arm() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await hold(openHand, frames: 15)
        #expect(await engine.state == .armed)
    }

    private mutating func startScrolling() async {
        await arm()
        await hold(twoFingerPose, frames: 6)
        #expect(await engine.state == Self.scrolling)
    }

    private mutating func startZooming() async {
        await arm()
        await pinch(at: 0.1, frames: 6)
        #expect(await engine.state == Self.zooming)
    }

    /// The fingers drop and stay down for a moment.
    private mutating func swipeDown() async {
        for indexTipOffset in [0.45, -0.1, -0.65, -1.2, -1.2, -1.2, -1.2] {
            await show(makeHandFrame(
                at: seconds,
                fingerRatios: twoFingerPose,
                indexTipOffset: indexTipOffset,
                palmRise: 0.7
            ))
        }
    }

    private mutating func movePinch(from start: Double, to end: Double) async {
        for frame in 1...6 {
            await pinch(at: start + (end - start) * Double(frame) / 6, frames: 1)
        }
    }

    private mutating func pinch(at fingertipDistance: Double, frames: Int) async {
        for _ in 0..<frames {
            await show(makePinchFrame(at: seconds, fingertipDistance: fingertipDistance))
        }
    }

    private mutating func hold(_ fingerRatios: FingerRatios, fingertipDistance: Double? = nil, frames: Int) async {
        for _ in 0..<frames {
            await show(makeHandFrame(at: seconds, fingerRatios: fingerRatios, fingertipDistance: fingertipDistance))
        }
    }

    private mutating func loseHand(frames: Int) async {
        for _ in 0..<frames {
            await engine.handle(.handReading(.noHand(at: testStart.addingTimeInterval(seconds))))
            frameCount += 1
        }
    }

    private var seconds: TimeInterval { Double(frameCount) / 30 }

    private mutating func show(_ frame: HandFrame) async {
        await engine.handle(.handReading(.hand(frame)))
        frameCount += 1
    }
}
