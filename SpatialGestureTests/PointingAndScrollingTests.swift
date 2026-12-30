import CoreGraphics
import Foundation
import Testing

/// G1 to G3 and G6: going over from pointing to scrolling and back.
struct PointingAndScrollingTests {
    private let twoFingers = pointingHand.with { $0.middle = 1.35 }

    @Test func raisingTheMiddleFingerGoesOverToScrollingAndBack() async throws {
        let mac = await SimulatedMac.pointing()
        await mac.show(twoFingers, for: 0.4)
        // A swipe comes from the fingers: slowly down, quickly up.
        for _ in 0..<2 {
            await mac.show(for: 0.33) { swiped(-1.5 * smoothStep($0 / 0.33)) }
            await mac.show(for: 0.17) { swiped(-1.5 + 1.5 * smoothStep($0 / 0.17)) }
        }
        await mac.show(twoFingers, for: 0.1)
        #expect(mac.lastEnd == .scroll)
        #expect(mac.scrolls.totalPixels != 0)
        #expect(await mac.engine.state == .activeContinuous(.scroll))

        let curledAt = mac.time
        await mac.show(pointingHand, for: 0.6)
        #expect(mac.isPointing)
        #expect((0.29...0.45).contains(try #require(mac.latestEventTime) - curledAt))
        #expect(await mac.engine.state == .activeContinuous(.point))
    }

    /// In recordings the first flick came right after the middle finger was up. The usual 0.15 s are too long for it.
    @Test func aScrollIsReadyForAFlickRightAfterTheMiddleFingerIsUp() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(twoFingers, for: 0.13)

        #expect(mac.lastEnd == .scroll)
        #expect(await mac.engine.state == .activeContinuous(.scroll))
    }

    @Test func aBriefPointingMomentDoesNotEndAScroll() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(twoFingers, for: 0.4)
        await mac.show(for: 0.3) { twoFingers.moved(0, -0.6 * smoothStep($0 / 0.3)) }
        await mac.show(pointingHand.moved(0, -0.6), for: 0.13)
        #expect(!mac.isPointing)
        await mac.show(twoFingers.moved(0, -0.6), for: 0.3)

        #expect(mac.startCount == 1)
    }

    @Test func aBrokenPoseDoesNotEndAScroll() async {
        let mac = SimulatedMac()
        await mac.show(twoFingers, for: 0.6)
        #expect(await mac.engine.state == .activeContinuous(.scroll))
        for picture in 0..<30 { await mac.show(picture % 3 == 2 ? twoFingers : pointingHand) }

        #expect(mac.startCount == 0)
    }

    @Test func pointingStopsTheGlideOfAScroll() async {
        let mac = SimulatedMac()
        await mac.show(twoFingers, for: 0.6)
        await mac.show(for: 0.2) { swiped(-1.5 * smoothStep($0 / 0.2)) }
        let stopCount = mac.scrolls.stopCount
        await mac.show(pointingHand, for: 0.6)

        #expect(mac.isPointing)
        #expect(mac.scrolls.stopCount > stopCount)
    }

    /// The scroll must be over, or the next one could not take over from pointing.
    @Test func scrollingTakesOverAgainRightAfterPointingBegan() async {
        let mac = SimulatedMac()
        await mac.show(twoFingers, for: 0.6)
        await mac.show(pointingHand, for: 0.4)
        #expect(mac.isPointing)
        await mac.show(twoFingers, for: 0.13)

        #expect(mac.lastEnd == .scroll)
        #expect(await mac.engine.state == .activeContinuous(.scroll))
    }

    @Test func aCutOffMiddleFingertipDoesNotScrollWhilePointing() async {
        let atTheTop = pointingHand.with { $0.palm.y = 0.78 }
        let mac = await SimulatedMac.pointing(atTheTop)
        #expect(mac.isPointing)
        let cutOff = atTheTop.with { $0.hidden = [.middleTip] }
        await mac.show(cutOff, for: 0.09)
        #expect(mac.isPointing)
        await mac.show(for: 0.4) { cutOff.moved(0, -0.6 * smoothStep($0 / 0.4)) }

        #expect(mac.lastEnd != .scroll)
        #expect(mac.scrolls.totalPixels == 0)
    }

    private func swiped(_ way: Double) -> SimulatedHand {
        twoFingers.with { $0.indexTipOffset.y = way }
    }
}
