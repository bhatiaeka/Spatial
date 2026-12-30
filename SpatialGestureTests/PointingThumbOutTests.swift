import CoreGraphics
import Foundation
import Testing

/// G1 and G4: which place of the thumb counts as out, and what a hidden index knuckle changes.
struct PointingThumbOutTests {
    /// The fingertip is 1.4 hand lengths from a thumb that lies against the hand. In a recording, pointing with it kept
    /// turning into zooming.
    private let longFinger = pointingHand.with {
        ($0.index, $0.thumb, $0.thumbKnuckle) = (1.6, SIMD2(-0.3, -0.1), SIMD2(-0.35, -0.6))
    }
    private let thumbOut = pointingHand.with {
        ($0.index, $0.thumb, $0.thumbKnuckle) = (1.6, SIMD2(-0.95, -0.35), SIMD2(-0.4, -0.6))
    }

    /// Against the hand, or folded across the palm.
    @Test(arguments: [SIMD2(-0.3, -0.1), SIMD2(0.15, -0.75)])
    func aLongFingerPointsAndDoesNotZoom(_ thumb: SIMD2<Double>) async {
        let hand = longFinger.with { $0.thumb = thumb }
        let mac = SimulatedMac()
        await mac.show(hand, for: 1)
        await mac.show(for: 2) { hand.moved(0.8 * sin(3 * $0)) }

        #expect(mac.events == [.started])
        #expect(mac.zooms.logFactors.isEmpty)
        #expect(mac.scrolls.totalPixels == 0)
    }

    @Test func aTurnedHandWithAThumbAlongTheFingerGoesOnPointing() async {
        let mac = await SimulatedMac.pointing(longFinger)
        await mac.show(thumbOut.with { $0.thumbKnuckle = SIMD2(-0.8, -0.9) }, for: 1)

        #expect(mac.events == [.started])
    }

    @Test func aThumbThatPointsAwayFromTheFingerZooms() async {
        let mac = await SimulatedMac.pointing(longFinger)
        await mac.show(thumbOut, for: 0.6)

        #expect(mac.lastEnd == .zoom)
    }

    @Test func aHandRaisedWithTheThumbOutZoomsAsBefore() async {
        let mac = SimulatedMac()
        await mac.show(thumbOut.with { $0.thumb.x = -0.8 }, for: 0.6)

        #expect(await mac.engine.state == .activeContinuous(.zoom))
        #expect(mac.startCount == 0)
    }

    /// Pointing measures with the hand's size at the start. If zooming used another one, the cursor would stand still
    /// here, but no zoom would start.
    @Test func aHandThatCameNearerZoomsOnceTheThumbStopsTheCursor() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 1) { seconds in pointingHand.with { $0.length = 0.2 + 0.04 * seconds } }
        await mac.show(pointingHand.with { ($0.length, $0.thumb.x) = (0.24, -0.75) }, for: 0.6)

        #expect(mac.lastEnd == .zoom)
    }

    @Test func aHandThatLeanedBackDoesNotZoomWhileTheThumbLetsTheCursorMove() async {
        let mac = await SimulatedMac.pointing(longFinger)
        await mac.show(for: 2) { seconds in longFinger.with { $0.length = 0.2 - 0.02 * seconds } }
        let leaningBack = longFinger.with {
            ($0.length, $0.thumb, $0.thumbKnuckle) = (0.16, SIMD2(-0.9, -0.35), SIMD2(-0.4, -0.6))
        }
        await mac.show(for: 1) { leaningBack.moved(0.5 * $0) }

        #expect(mac.events == [.started])
        #expect(mac.cursor.position.x > SimulatedCursor.screenCenter.x + 30)
    }

    // MARK: A hidden index knuckle

    @Test func aHiddenIndexKnuckleZoomsAsBefore() async {
        let mac = SimulatedMac()
        await mac.show(longFinger.with { ($0.thumb, $0.hidden) = (SIMD2(-0.3, -0.1), [.indexMCP]) }, for: 0.6)

        #expect(await mac.engine.state == .activeContinuous(.zoom))
    }

    @Test func aThumbThatIsOutZoomsAlsoIfTheIndexKnuckleIsHiddenNowAndThen() async {
        let mac = await SimulatedMac.pointing()
        for picture in 0..<18 {
            await mac.show(pointingHand.with {
                ($0.thumb.x, $0.hidden) = (-1.15, picture % 5 == 4 ? [.indexMCP] : [])
            })
        }

        #expect(mac.lastEnd == .zoom)
    }

    @Test func aThumbThatWasOutForAMomentDoesNotZoomWhileTheIndexKnuckleIsHidden() async {
        let mac = await SimulatedMac.pointing(longFinger)
        for _ in 0..<2 { await mac.show(thumbOut) }
        await mac.show(longFinger.with { $0.hidden = [.indexMCP] }, for: 0.5)
        // The thumb goes out again before the knuckle is seen. The hold starts over.
        await mac.show(thumbOut.with { $0.hidden = [.indexMCP] }, for: 0.1)
        for _ in 0..<2 { await mac.show(thumbOut) }

        #expect(mac.events == [.started])
        #expect(mac.zooms.logFactors.isEmpty)
    }

    @Test func aHiddenIndexKnuckleWhilePointingDoesNotZoom() async {
        let mac = await SimulatedMac.pointing(longFinger)
        await mac.show(longFinger.with { $0.hidden = [.indexMCP] }, for: 1)

        #expect(mac.events == [.started])
    }

    /// Before the app knew pointing, fingers that came closer started the hold over, whatever was hidden.
    @Test func withoutPointingAHiddenIndexKnuckleDoesNotKeepTheHold() async {
        // Just far enough apart, and just not.
        let apart = pointingHand.with { ($0.index, $0.thumb) = (1.6, SIMD2(-0.8, 0.25)) }
        let closer = apart.with { ($0.thumb.y, $0.hidden) = (0.55, [.indexMCP]) }
        let mac = SimulatedMac()
        for picture in 0..<30 { await mac.show(picture % 4 == 3 ? closer : apart) }

        #expect(mac.zooms.logFactors.isEmpty)
        #expect(await mac.engine.state != .activeContinuous(.zoom))
    }
}
