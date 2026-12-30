import CoreGraphics
import Foundation
import Testing

/// G2, G4 and G5: how a pointing hand starts to zoom.
struct PointingAndZoomingTests {
    private let touching = pointingHand.with {
        ($0.index, $0.thumb, $0.thumbKnuckle) = (0.8, SIMD2(0.02, 0.18), SIMD2(-0.4, -0.5))
    }
    private let open = pointingHand.with {
        ($0.index, $0.thumb, $0.thumbKnuckle) = (1.4, SIMD2(-1.1, -0.2), SIMD2(-0.4, -0.5))
    }
    /// Fingertips 2 hand lengths apart.
    private let wideOpen = pointingHand.with {
        ($0.index, $0.thumb, $0.thumbKnuckle) = (1.4, SIMD2(-1.5, -0.3), SIMD2(-0.4, -0.5))
    }
    /// The index fingertip came to the thumb, which stayed where it was.
    private let bentToThumb = pointingHand.with { ($0.index, $0.indexTipOffset) = (0.88, SIMD2(-0.25, 0)) }

    private func between(_ first: SimulatedHand, _ second: SimulatedHand, _ share: Double) -> SimulatedHand {
        first.with {
            $0.index += (second.index - first.index) * share
            $0.indexTipOffset += (second.indexTipOffset - first.indexTipOffset) * share
            $0.thumb += (second.thumb - first.thumb) * share
        }
    }

    // MARK: Zooming out

    @Test func movingTheThumbOutGoesOverToZoomingAndBack() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { seconds in pointingHand.with { $0.thumb.x = -0.35 - 4 * seconds } }
        await mac.show(pointingHand.with { $0.thumb.x = -1.15 }, for: 0.5)
        #expect(mac.lastEnd == .zoom)

        await mac.show(pointingHand, for: 0.6)
        #expect(mac.isPointing)
    }

    @Test func aThumbThatIsOutForAQuarterOfASecondZoomsNothing() async {
        let mac = await SimulatedMac.pointing()
        for _ in 0..<3 {
            await mac.show(pointingHand.with { $0.thumb.x = -1.15 }, for: 0.23)
            await mac.show(pointingHand, for: 0.3)
        }

        #expect(mac.events == [.started])
        #expect(mac.zooms.logFactors.isEmpty)
    }

    /// The hand is also nearer to the camera at first, or tilted, so that its size in the picture changes.
    @Test(arguments: [0.2, 0.24, 0.17])
    func aThumbBetweenRestAndOutDoesNotSwitchBackAndForth(_ lengthAtStart: Double) async {
        for reach in stride(from: 0.6, through: 1.2, by: 0.05) {
            let mac = await SimulatedMac.pointing(pointingHand.with { $0.length = lengthAtStart })
            mac.noise = 0.001
            await mac.show(for: 0.5) { seconds in
                pointingHand.with { $0.length = lengthAtStart + (0.2 - lengthAtStart) * seconds / 0.5 }
            }
            await mac.show(pointingHand.with { $0.thumb = SIMD2(-reach, 0.1) }, for: 5)

            #expect(mac.events.count <= 2, "thumb at \(reach)")
        }
    }

    /// The hand may sink that low while pointing, but a zoom needs it in the usual area.
    @Test func aHandThatSankDoesNotStartToZoom() async {
        let low = pointingHand.with { $0.palm.y = 0.21 }
        let mac = await SimulatedMac.pointing(pointingHand.with { $0.palm.y = 0.3 })
        await mac.show(for: 0.6) { seconds in low.with { $0.palm.y = 0.3 - 0.09 * smoothStep(seconds / 0.6) } }
        await mac.show(low.with { $0.thumb.x = -1.15 }, for: 0.6)

        #expect(mac.events == [.started])
    }

    /// In a recording the fingers were wide apart for only 0.2 s, and the next opening zoomed in.
    @Test func aQuickWideSpreadZoomsOut() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.1) { between(pointingHand, wideOpen, $0 / 0.1) }
        await mac.show(wideOpen, for: 0.15)
        await mac.show(for: 0.2) { between(wideOpen, touching, $0 / 0.2) }
        await mac.show(touching, for: 0.3)
        await mac.show(for: 0.2) { between(touching, wideOpen, $0 / 0.2) }

        #expect(mac.lastEnd == .zoom)
        #expect(mac.zooms.logFactors.contains { $0 < 0 })
        #expect(!mac.zooms.logFactors.contains { $0 > 0 })
    }

    // MARK: Zooming in

    @Test func pinchingGoesOverToZooming() async {
        let mac = await SimulatedMac.pointing()
        let pinching = pointingHand.with { ($0.index, $0.thumb) = (1.15, SIMD2(-0.05, 0.62)) }
        await mac.show(for: 0.2) { between(pointingHand, pinching, $0 / 0.2) }
        await mac.show(pinching, for: 0.4)

        #expect(!mac.isPointing)
        #expect(await mac.engine.state == .activeContinuous(.zoom))
    }

    /// In a recording four quick pinches to zoom in made the page smaller four times.
    @Test func quickPinchesRightAfterPointingZoomIn() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.15) { between(pointingHand, touching, $0 / 0.15) }
        for _ in 0..<3 {
            await mac.show(touching, for: 0.15)
            await mac.show(for: 0.2) { between(touching, open, $0 / 0.2) }
            await mac.show(open, for: 0.4)
            await mac.show(for: 0.2) { between(open, touching, $0 / 0.2) }
        }

        #expect(await mac.engine.state == .activeContinuous(.zoom))
        #expect(mac.zooms.logFactors.contains { $0 > 0 })
        #expect(!mac.zooms.logFactors.contains { $0 < 0 })
    }

    /// In a recording the index finger came to the thumb, and only then both opened.
    @Test func aPinchMadeByTheIndexFingerAloneZoomsIn() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { between(pointingHand, bentToThumb, $0 / 0.2) }
        await mac.show(bentToThumb, for: 0.15)
        await mac.show(for: 0.2) { between(bentToThumb, wideOpen, $0 / 0.2) }
        await mac.show(wideOpen, for: 0.4)
        await mac.show(for: 0.2) { between(wideOpen, touching, $0 / 0.2) }
        await mac.show(for: 0.2) { between(touching, wideOpen, $0 / 0.2) }

        #expect(mac.zooms.logFactors.contains { $0 > 0 })
        #expect(!mac.zooms.logFactors.contains { $0 < 0 })
    }

    /// Pointing begins again on the way from the touch to the wide spread.
    @Test func aPinchThatPassesThroughPointingZoomsIn() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { between(pointingHand, bentToThumb, $0 / 0.2) }
        await mac.show(bentToThumb, for: 0.25)
        await mac.show(for: 0.1) { between(bentToThumb, pointingHand, $0 / 0.1) }
        await mac.show(pointingHand, for: 0.15)
        #expect(mac.events == [.started, .ended(.bent), .started])
        await mac.show(for: 0.1) { between(pointingHand, open, $0 / 0.1) }
        await mac.show(for: 0.6) { between(open, wideOpen, $0 / 0.6) }

        #expect(mac.zooms.logFactors.contains { $0 > 0 })
        #expect(!mac.zooms.logFactors.contains { $0 < 0 })
    }

    @Test func aBentFingerOnARestingThumbDoesNotZoom() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { between(pointingHand, bentToThumb, $0 / 0.2) }
        await mac.show(bentToThumb, for: 1.5)
        #expect(mac.lastEnd == .bent)
        await mac.show(for: 0.3) { between(bentToThumb, pointingHand, $0 / 0.3) }
        await mac.show(pointingHand, for: 0.3)

        #expect(mac.zooms.logFactors.isEmpty)
        #expect(mac.isPointing)
    }

    /// The fingertip touches the thumb without being curled. In seconds, also after pointing is long over.
    @Test(arguments: [0.5, 1.3])
    func aTouchOfTheRestingThumbStaysHeldBack(_ seconds: Double) async {
        let hand = pointingHand.with { $0.thumb = SIMD2(-0.35, 0.45) }
        let touchingThumb = hand.with { ($0.index, $0.indexTipOffset) = (1.02, SIMD2(-0.296, -0.06)) }
        let mac = await SimulatedMac.pointing(hand)
        #expect(mac.isPointing)
        await mac.show(for: 0.2) { between(hand, touchingThumb, $0 / 0.2) }
        await mac.show(touchingThumb, for: seconds)
        await mac.show(for: 0.3) { between(touchingThumb, hand, $0 / 0.3) }

        #expect(mac.zooms.logFactors.isEmpty)
    }

    /// Pointing ended by the bend alone. In seconds from then to the touch.
    @Test(arguments: [(0.5, false), (1.3, true)])
    func aTouchOfTheRestingThumbZoomsAgainOneSecondAfterPointing(_ seconds: Double, _ zooms: Bool) async {
        let hand = pointingHand.with { $0.thumb = SIMD2(-0.35, 0.45) }
        let touchingThumb = hand.with { ($0.index, $0.indexTipOffset) = (1.02, SIMD2(-0.296, -0.06)) }
        let bent = hand.with { ($0.index, $0.indexTipOffset) = (1.1, SIMD2(0.4, 0)) }
        let mac = await SimulatedMac.pointing(hand)
        await mac.show(bent, for: seconds)
        #expect(mac.lastEnd == .bent)
        await mac.show(touchingThumb, for: 0.6)
        await mac.show(for: 0.3) { between(touchingThumb, hand, $0 / 0.3) }

        #expect(mac.zooms.logFactors.isEmpty != zooms)
    }

    @Test func theSameTouchZoomsWithoutPointingBeforeIt() async {
        let hand = pointingHand.with { $0.thumb = SIMD2(-0.35, 0.45) }
        let touchingThumb = hand.with { ($0.index, $0.indexTipOffset) = (1.02, SIMD2(-0.296, -0.06)) }
        let mac = SimulatedMac()
        await mac.show(touchingThumb, for: 0.6)
        await mac.show(for: 0.3) { between(touchingThumb, hand, $0 / 0.3) }

        #expect(!mac.zooms.logFactors.isEmpty)
    }
}
