import Foundation
import Testing

/// How the user shows which way to zoom, at 30 camera frames per second. The hand is 0.2 frame heights long.
struct ZoomDirectionTests {
    private static let zooming = EngineState.activeContinuous(.zoom)

    private let zooms = ZoomRecorder()
    private let engine: GestureEngine
    private var palmHeight = 0.6
    private var time = 0.0
    /// The camera is slower until the hand is armed, but most tests do not depend on it.
    private var secondsPerFrame = 1.0 / 30

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: ScrollRecorder(), pageZoomer: zooms)
    }

    @Test mutating func pullingTheHandUpWhileClosingZoomsOut() async {
        await zoomIn()
        #expect(await factor { await $0.close(frames: 4, raisingHandBy: 0.1) } < 0.6)

        // The direction stays, also without a pull.
        #expect(await factor { await $0.spread() } == 1)
        #expect(await factor { await $0.close(frames: 4) } < 0.6)
    }

    @Test mutating func aPullThatStartsAndEndsLaterThanTheFingersZoomsOutOnce() async {
        await zoomIn()
        let pullFactor = await factor {
            await $0.close(frames: 4, raisingHandBy: 0.03)
            await $0.raiseHand(by: 0.06, frames: 4)
        }
        #expect(pullFactor < 0.6 && pullFactor > 0.4)
        #expect(zooms.fastestGlide > 0)
    }

    @Test(arguments: [(framesBeforeClosing: 0, zoomsOut: true), (6, false)])
    mutating func theHandMayRiseShortlyBeforeTheFingersClose(framesBeforeClosing: Int, zoomsOut: Bool) async {
        await zoomIn()
        await raiseHand(by: 0.1, frames: 3, fingertipDistance: 2)
        await pinch(at: 2, frames: framesBeforeClosing)
        #expect(await factor { await $0.close(frames: 4) } == 1 ? !zoomsOut : zoomsOut)
    }

    @Test mutating func aPullIsNotLostWhenTheCameraDropsFrames() async {
        await zoomIn()
        let factor = await factor {
            await $0.close(frames: 1, raisingHandBy: 0.1)
            $0.time += 0.1
            await $0.pinch(at: 0.1, frames: 1)
        }
        #expect(factor < 0.6)
    }

    /// The hand rises just as much as in a pull, but only while the fingers spread.
    @Test(arguments: [3, 4]) mutating func raisingTheHandWhileSpreadingIsNoPull(frames: Int) async {
        await enableTracking()
        await pinch(at: 0.1, frames: 12)
        for frame in 1...frames {
            palmHeight += 0.09 / Double(frames)
            await pinch(at: 0.1 + 1.9 * Double(frame) / Double(frames), frames: 1)
        }
        #expect(await factor { await $0.close(frames: 4) } == 1)
        #expect(await factor { await $0.spread() } > 1.5)
    }

    /// The hand rises as much as in a pull, but partly after the fingers started to spread again.
    @Test mutating func spreadingAgainRightAfterMovingBackZoomsIn() async {
        await zoomIn()
        let factor = await factor {
            await $0.close(frames: 4, raisingHandBy: 0.03)
            await $0.raiseHand(by: 0.03, frames: 1, fingertipDistance: 0.9)
            await $0.pinch(at: 2, frames: 1)
        }
        #expect(factor > 1.5)
    }

    @Test(arguments: [(frames: 4, rise: 0.0), (4, 0.045), (4, -0.1), (5, 0.1), (12, 0.1)])
    mutating func otherMovesBackDoNotZoom(frames: Int, rise: Double) async {
        await zoomIn()
        #expect(await factor { await $0.close(frames: frames, raisingHandBy: rise) } == 1)
        #expect(await factor { await $0.spread() } > 1.5)
    }

    @Test mutating func raisingTheHandAfterMovingBackDoesNotZoom() async {
        await zoomIn()
        let factor = await factor {
            await $0.close(frames: 4)
            await $0.pinch(at: 0.1, frames: 5)
            await $0.raiseHand(by: 0.15, frames: 4)
        }
        #expect(factor == 1)
    }

    /// A quick user closes the fingers while the hand is still coming up. The hand is armed after 0.2 s, and until then
    /// the camera is slower.
    @Test(arguments: [(framesApart: 1, framesPerSecond: 30.0), (6, 30), (1, 15), (3, 15)])
    mutating func aHandThatComesUpSpreadZoomsOutEvenIfItClosesTooEarly(
        framesApart: Int,
        framesPerSecond: Double
    ) async {
        await enableTracking()
        secondsPerFrame = 1 / framesPerSecond
        await pinch(at: 2, frames: framesApart)
        secondsPerFrame = 1.0 / 30
        await pinch(at: 0.1, frames: 10)
        await expectTheNextCloseToZoomOut()
    }

    @Test mutating func anEarlyCloseCountsWhenTheHandIsLostInBetween() async {
        await enableTracking()
        await pinch(at: 2, frames: 3)
        await engine.handle(.handReading(.noHand(at: testStart.addingTimeInterval(time))))
        time += secondsPerFrame
        await pinch(at: 0.1, frames: 10)
        await expectTheNextCloseToZoomOut()
    }

    @Test mutating func theFingersMayTouchTwiceAfterAnEarlyClose() async {
        await enableTracking()
        await pinch(at: 2, frames: 3)
        await pinch(at: 0.1, frames: 5)
        await pinch(at: 0.8, frames: 8)
        await pinch(at: 0.1, frames: 6)
        await expectTheNextCloseToZoomOut()
    }

    private mutating func expectTheNextCloseToZoomOut() async {
        await spread()
        await pinch(at: 2, frames: 4)
        #expect(zooms.totalFactor == 1)
        #expect(await factor { await $0.close(frames: 4) } < 0.6)
    }

    @Test mutating func aRealZoomOutIsNoEarlyClose() async {
        await enableTracking()
        await pinch(at: 2, frames: 12)
        #expect(await factor { await $0.close(frames: 4) } < 0.6)
        await show(openHand, frames: 6)
        await pinch(at: 0.1, frames: 6)

        #expect(await factor { await $0.spread() } > 1.5)
    }

    @Test mutating func anEarlyCloseIsForgottenWhenTheClockIsSetBack() async {
        await enableTracking()
        await pinch(at: 2, frames: 3)
        time -= 3600
        await pinch(at: 0.8, frames: 10)
        await pinch(at: 0.1, frames: 6)

        #expect(await factor { await $0.spread() } > 1.5)
    }

    @Test mutating func anEarlyCloseIsSoonForgotten() async {
        await enableTracking()
        await pinch(at: 2, frames: 3)
        await pinch(at: 0.8, frames: 32)
        await pinch(at: 0.1, frames: 6)

        #expect(await factor { await $0.spread() } > 1.5)
    }

    @Test mutating func aHandThatComesUpSpreadCanStillZoomInAfterALongerTouch() async {
        await enableTracking()
        await pinch(at: 2, frames: 3)
        await close(frames: 2)
        await pinch(at: 0.1, frames: 12)

        #expect(await factor { await $0.spread() } > 1.5)
    }

    @Test mutating func aHandThatSinksGoesOnZooming() async {
        await zoomIn()
        palmHeight = 0.2
        await close(frames: 4)
        await pinch(at: 0.1, frames: 20)

        #expect(await factor { await $0.spread() } > 1.5)
    }

    @Test mutating func aHandThatSankCannotStartScrolling() async {
        await zoomIn()
        palmHeight = 0.2
        await show(twoFingerPose, frames: 6)
        #expect(await engine.state == Self.zooming)
    }

    @Test mutating func zoomingCannotStartWithALowHand() async {
        palmHeight = 0.2
        await enableTracking()
        await pinch(at: 0.1, frames: 20)
        #expect(await engine.state == .idle)
    }

    private func enableTracking() async {
        await engine.handle(.trackingEnabled(at: testStart))
    }

    private mutating func zoomIn() async {
        await enableTracking()
        await pinch(at: 0.1, frames: 12)
        await spread()
        await pinch(at: 2, frames: 4)
        #expect(zooms.totalFactor > 1.5)
    }

    /// How much the page zooms during the movement.
    private mutating func factor(during movement: (inout Self) async -> Void) async -> Double {
        zooms.forgetMovements()
        await movement(&self)
        return zooms.totalFactor
    }

    private mutating func spread() async {
        for frame in 1...6 {
            await pinch(at: 0.1 + 1.9 * Double(frame) / 6, frames: 1)
        }
    }

    private mutating func close(frames: Int, raisingHandBy rise: Double = 0) async {
        for frame in 1...frames {
            palmHeight += rise / Double(frames)
            await pinch(at: 2 - 1.9 * Double(frame) / Double(frames), frames: 1)
        }
    }

    private mutating func raiseHand(by rise: Double, frames: Int, fingertipDistance: Double = 0.1) async {
        for _ in 0..<frames {
            palmHeight += rise / Double(frames)
            await pinch(at: fingertipDistance, frames: 1)
        }
    }

    private mutating func pinch(at fingertipDistance: Double, frames: Int) async {
        for _ in 0..<frames {
            await show(makePinchFrame(at: time, fingertipDistance: fingertipDistance, palmHeight: palmHeight))
        }
    }

    private mutating func show(_ fingerRatios: FingerRatios, frames: Int) async {
        for _ in 0..<frames {
            await show(makeHandFrame(at: time, palmFraction: SIMD2(0.5, palmHeight), fingerRatios: fingerRatios))
        }
    }

    private mutating func show(_ frame: HandFrame) async {
        await engine.handle(.handReading(.hand(frame)))
        time += secondsPerFrame
    }
}
