import CoreGraphics
import Foundation
import Testing

/// F5, F7 and F13: what stops the cursor while the hand stays up, and where it is left.
struct PointingLiftOffTests {
    private let center = SimulatedCursor.screenCenter
    private static let fingerUp = pointingHand.with { $0.straightFinger = SIMD2(0, 1) }

    /// The hand stays, and the straight finger tips forward from its knuckle. The camera sees it get shorter.
    private static func tippedForward(_ share: Double) -> SimulatedHand {
        fingerUp.with { $0.straightFinger = SIMD2(0.35 * share, 1 - 1.3 * share) }
    }

    /// Moves 0.6 hand lengths and rests there.
    private func restingAfterAMove(
        of hand: SimulatedHand = pointingHand
    ) async -> (mac: SimulatedMac, hand: SimulatedHand, place: CGPoint) {
        let mac = await SimulatedMac.pointing(hand)
        await mac.show(for: 0.5) { hand.moved(0.6 * smoothStep($0 / 0.5)) }
        await mac.show(hand.moved(0.6), for: 0.5)
        return (mac, hand.moved(0.6), mac.cursor.position)
    }

    // MARK: Bending

    @Test func bendingAfterARestLeavesTheCursorWhereItWas() async {
        let (mac, hand, place) = await restingAfterAMove()
        await mac.show(for: 0.2) { seconds in hand.with { $0.index = 1.35 - 2.5 * seconds } }
        await mac.show(hand.with { $0.index = 0.9 }, for: 0.2)

        #expect(mac.lastEnd == .bent)
        #expect(distance(mac.cursor.position, place) < 10)
    }

    @Test func bendingInTheMiddleOfAStrokeKeepsMostOfIt() async {
        let mac = await SimulatedMac.pointing(
            pointingHand.moved(-1),
            cursor: SimulatedCursor(at: CGPoint(x: 100, y: 500))
        )
        await mac.show(for: 0.4) { pointingHand.moved(-1 + 2.5 * $0) }
        let way = mac.cursor.position.x - 100
        await mac.show(for: 0.3) { seconds in
            pointingHand.moved(2.5 * seconds).with { $0.index = 1.35 - 2.5 * seconds }
        }

        #expect(mac.lastEnd == .bent)
        #expect(mac.cursor.position.x - 100 > way / 2)
    }

    @Test func aBendInAStrokeGoesBackToWhereTheFingerBeganToBend() async throws {
        let mac = await SimulatedMac.pointing(
            pointingHand.moved(-1.5),
            cursor: SimulatedCursor(at: CGPoint(x: 100, y: 500))
        )
        await mac.show(for: 0.6) { pointingHand.moved(-1.5 + 1.5 * $0) }
        let bendsAt = mac.time
        await mac.show(for: 0.4) { seconds in
            pointingHand.moved(-0.6 + 1.5 * seconds).with { $0.index = 1.35 - 0.75 * seconds }
        }

        #expect(mac.lastEnd == .bent)
        #expect((-0.07...0.11).contains(try #require(mac.wentBackTo) - bendsAt))
    }

    @Test func aFingerThatBendsWhileTheOthersRelaxIsALiftOff() async {
        let (mac, hand, place) = await restingAfterAMove()
        await mac.show(for: 0.35) { seconds in
            let share = min(1, seconds / 0.2)
            let relaxed = 0.8 + 0.42 * share
            return hand.with {
                $0.index = 1.35 - 0.3 * share
                ($0.middle, $0.ring, $0.little) = (relaxed, relaxed, relaxed)
            }
        }

        #expect(mac.lastEnd == .bent)
        #expect(distance(mac.cursor.position, place) < 10)
    }

    @Test func aBentFingertipThatGetsHiddenIsALiftOff() async throws {
        let (mac, hand, place) = await restingAfterAMove(of: Self.fingerUp)
        await mac.show(for: 0.2) { seconds in hand.with { $0.fold = min(0.8, 8 * seconds) } }
        #expect(mac.isPointing)
        let hiddenAt = mac.time
        await mac.show(hand.with { ($0.fold, $0.hidden) = (0.8, [.indexTip]) }, for: 0.3)

        #expect(mac.lastEnd == .bent)
        #expect(try #require(mac.latestEventTime) - hiddenAt < 0.12)
        #expect(distance(mac.cursor.position, place) < 10)
    }

    /// The palm is still seen, too high and too slow to count as lowered by itself. In hand lengths per second. Another
    /// joint can be hidden before the fingertip.
    @Test(arguments: [1.0, 2], [[], [HandJoint.indexDIP]])
    func aBentFingertipThatGetsHiddenWhileTheHandFallsIsLowering(
        _ speed: Double,
        _ joints: Set<HandJoint>
    ) async throws {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        await mac.show(for: 0.2) { Self.fingerUp.moved(0, -speed * $0) }
        await mac.show(for: 0.1) { seconds in
            Self.fingerUp.moved(0, -speed * (0.2 + seconds)).with {
                ($0.fold, $0.hidden) = (0.8, seconds > 0.05 ? joints : [])
            }
        }
        #expect(mac.isPointing)
        let hiddenAt = mac.time
        await mac.show(for: 0.3) { seconds in
            Self.fingerUp.moved(0, -speed * (0.3 + seconds)).with { ($0.fold, $0.hidden) = (0.8, [.indexTip]) }
        }

        #expect(mac.lastEnd == .lowered(.notSeen))
        // 0.1 s after the last picture with the fingertip.
        #expect((0.06...0.08).contains(try #require(mac.latestEventTime) - hiddenAt))
        #expect(distance(mac.cursor.position, center) <= 10)
    }

    /// A tipped finger with a hidden joint looks bent. The move down goes on when it is seen again.
    @Test(arguments: [HandJoint.indexMCP, .indexPIP, .indexDIP], [1.0, 2])
    func aStraightFingerWithHiddenJointsGoesOnMovingDown(_ hiddenJoint: HandJoint, _ speed: Double) async {
        let start = Self.fingerUp.moved(0, 0.5), tipped = Self.tippedForward(1).moved(0, 0.5)
        let mac = await SimulatedMac.pointing(start)
        await mac.show(for: 0.4) { Self.tippedForward(smoothStep($0 / 0.4)).moved(0, 0.5) }
        await mac.show(for: 0.3) { tipped.moved(0, -speed * $0) }
        let lowest = mac.cursor.position.y
        await mac.show(tipped.moved(0, -speed * 0.3).with { $0.hidden = [hiddenJoint] })
        await mac.show(for: 0.1) { seconds in
            tipped.moved(0, -speed * (0.33 + seconds)).with { $0.hidden = [.indexTip] }
        }
        await mac.show(tipped.moved(0, -speed * 0.45), for: 0.3)

        #expect(mac.events == [.started])
        #expect(mac.cursor.position.y >= lowest)
    }

    /// The hand rests, or comes to rest while the fingertip is hidden. Its way down is in hand lengths.
    @Test(arguments: [HandJoint.indexMCP, .indexPIP, .indexDIP], [0, 0.5])
    func aStraightFingerWithHiddenJointsStaysWhereItCameToRest(_ hiddenJoint: HandJoint, _ way: Double) async {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        await mac.show(for: 0.4) { Self.tippedForward(smoothStep($0 / 0.4)) }
        let tipped = { (seconds: Double) in Self.tippedForward(1).moved(0, -way * smoothStep(seconds / 0.3)) }
        await mac.show(for: 0.1) { tipped($0) }
        let lowest = mac.cursor.position.y
        await mac.show(tipped(0.1).with { $0.hidden = [hiddenJoint] })
        await mac.show(for: 0.27) { seconds in tipped(0.13 + seconds).with { $0.hidden = [.indexTip] } }
        await mac.show(tipped(0.4), for: 0.3)

        #expect(mac.events == [.started])
        #expect(mac.cursor.position.y >= lowest)
    }

    /// A palm that was moving down when it was last seen, long before the bend, says nothing about the hand now.
    @Test func aHiddenBentFingertipDoesNotRecallAnOldMoveDown() async {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        let tilted = Self.fingerUp.with { $0.length = 0.14 }
        // With the hidden palm, longer than a tilt may last.
        await mac.show(tilted, for: 1.5)
        await mac.show(for: 0.2) { tilted.moved(0, -1.5 * $0) }
        let palmHidden = tilted.moved(0, -0.3).with { $0.hidden = [.middleMCP] }
        await mac.show(for: 1) { palmHidden.moved(1.5 * $0) }
        let place = mac.cursor.position
        let bent = palmHidden.moved(1.5).with { $0.fold = 1 }
        for _ in 0..<2 { await mac.show(bent) }
        await mac.show(bent.with { $0.hidden = [.middleMCP, .indexTip] }, for: 0.5)

        #expect(mac.lastEnd == .bent)
        #expect(distance(mac.cursor.position, place) < 60)
    }

    // MARK: Tipping forward

    /// In recordings, long moves down ended as if the finger had been bent, and the cursor jumped back up.
    @Test func aStraightFingerThatTipsForwardGoesOnPointing() async {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        await mac.show(for: 0.4) { Self.tippedForward(smoothStep($0 / 0.4)) }
        await mac.show(Self.tippedForward(1), for: 1)

        #expect(mac.isPointing)
        #expect(mac.startCount == 1)
        #expect(mac.cursor.position.y - center.y > 300)
    }

    /// A hand that relaxes tips the finger forward, and only then bends it.
    @Test func aFingerThatTipsShortlyBeforeItBendsBringsTheCursorBack() async {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        await mac.show(Self.fingerUp, for: 0.4)
        await mac.show(for: 0.15) { Self.tippedForward(smoothStep($0 / 0.15)) }
        await mac.show(Self.tippedForward(1), for: 0.25)
        await mac.show(Self.tippedForward(1).with { $0.fold = 1 }, for: 0.2)

        #expect(mac.lastEnd == .bent)
        #expect(distance(mac.cursor.position, center) < 10)
    }

    @Test func aFingerThatTipsShortlyBeforeTheHandFallsBringsTheCursorBack() async {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        await mac.show(Self.fingerUp, for: 0.4)
        await mac.show(for: 0.15) { Self.tippedForward(smoothStep($0 / 0.15)) }
        await mac.show(Self.tippedForward(1), for: 0.25)
        await mac.show(for: 0.4) { Self.tippedForward(1).moved(0, -4 * $0) }

        #expect(mac.wasLowered)
        #expect(distance(mac.cursor.position, center) <= 10)
    }

    @Test func bendingATippedFingerLetsGoWhereItWas() async {
        let mac = await SimulatedMac.pointing(Self.fingerUp)
        await mac.show(for: 0.4) { Self.tippedForward(smoothStep($0 / 0.4)) }
        await mac.show(Self.tippedForward(1), for: 0.6)
        let place = mac.cursor.position
        await mac.show(for: 0.15) { seconds in Self.tippedForward(1).with { $0.fold = seconds / 0.15 } }
        await mac.show(Self.tippedForward(1).with { $0.fold = 1 }, for: 0.2)

        #expect(mac.lastEnd == .bent)
        #expect(distance(mac.cursor.position, place) < 10)
    }

    // MARK: The other fingers and the thumb

    @Test func anOpenMiddleFingerThatIsOnlySeenNowAndThenEndsPointing() async {
        let mac = await SimulatedMac.pointing()
        for picture in 0..<9 {
            await mac.show(pointingHand.with { hand in
                if picture.isMultiple(of: 3) { hand.middle = 1.3 } else { hand.hidden = [.middleTip] }
            })
        }

        #expect(mac.lastEnd == .otherFinger)
    }

    @Test func shortOpeningsOfTheMiddleFingerDoNotAddUp() async {
        let mac = await SimulatedMac.pointing()
        for _ in 0..<3 {
            for _ in 0..<2 { await mac.show(pointingHand.with { $0.middle = 1.3 }) }
            await mac.show(pointingHand, for: 0.3)
        }

        #expect(mac.events == [.started])
    }

    @Test func aHiddenMiddleFingerCountsAsOpenAfterAWhile() async {
        let mac = await SimulatedMac.pointing()
        let hidden = pointingHand.with { $0.hidden = [.middleTip] }
        await mac.show(for: 0.1) { hidden.moved(2 * $0) }
        #expect(mac.isPointing)
        #expect(mac.cursor.position.x > center.x + 5)
        await mac.show(hidden.moved(0.2), for: 0.2)

        #expect(mac.lastEnd == .otherFinger)
    }

    /// In a hand that points forward, the ring or little finger is often seen in the wrong place.
    @Test(arguments: [\SimulatedHand.little, \.ring])
    func oneOuterFingerSeenInTheWrongPlaceDoesNotStopTheCursor(
        _ finger: WritableKeyPath<SimulatedHand, Double> & Sendable
    ) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.5) { seconds in pointingHand.moved(0.8 * seconds).with { $0[keyPath: finger] = 1.4 } }

        #expect(mac.events == [.started])
        #expect(mac.cursor.position.x > center.x + 30)
    }

    @Test func bothOuterFingersEndPointing() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(pointingHand.with { ($0.ring, $0.little) = (1.4, 1.4) }, for: 0.3)

        #expect(mac.lastEnd == .otherFinger)
    }

    /// Out to the side, or near the fingertip.
    @Test(arguments: [SIMD2(-1.15, 0.2), SIMD2(-0.15, 0.85)])
    func aThumbOutsideItsLimitsStopsTheCursor(_ thumb: SIMD2<Double>) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(pointingHand.with { $0.thumb = thumb }, for: 0.1)
        let place = mac.cursor.position
        await mac.show(for: 0.1) { seconds in pointingHand.moved(seconds).with { $0.thumb = thumb } }

        #expect(mac.isPointing)
        #expect(distance(mac.cursor.position, place) < 1)
    }
}
