import CoreGraphics
import Foundation
import Testing

/// F14: a hand that goes down leaves the cursor where it was before. Speeds in hand lengths per second.
struct PointingLoweringTests {
    private let center = SimulatedCursor.screenCenter

    private func expectLowered(_ mac: SimulatedMac, backAt place: CGPoint, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(mac.wasLowered, "\(String(describing: mac.lastEnd))", sourceLocation: sourceLocation)
        #expect(distance(mac.cursor.position, place) <= 10, sourceLocation: sourceLocation)
    }

    @Test(arguments: [2.0, 3, 4, 6])
    func loweringTheHandBringsTheCursorBack(_ topSpeed: Double) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.4) { pointingHand.moved(0.5 * smoothStep($0 / 0.4)) }
        await mac.show(pointingHand.moved(0.5), for: 0.4)
        let place = mac.cursor.position
        // 3 hand lengths down, out of the picture.
        let seconds = 3 * 1.875 / topSpeed
        await mac.show(for: seconds) { elapsed in
            let hand = pointingHand.moved(0.5, -3 * smoothStep(elapsed / seconds))
            return hand.palm.y > 0.06 ? hand : nil
        }
        await mac.show(nil, for: 0.2)

        expectLowered(mac, backAt: place)
    }

    @Test func aFallIsRecognizedBeforeTheHandHasLeftThePicture() async throws {
        let mac = await SimulatedMac.pointing(pointingHand.moved(0, 1))
        let fallAt = mac.time
        await mac.show(for: 0.4) { pointingHand.moved(0, 1 - 3 * smoothStep($0 / 0.4)) }

        expectLowered(mac, backAt: center)
        #expect(try #require(mac.latestEventTime) - fallAt < 0.25)
    }

    @Test func sinkingUntilTheHandIsLowBringsTheCursorBack() async {
        let mac = await SimulatedMac.pointing(pointingHand.with { $0.palm.y = 0.4 })
        await mac.show(for: 1.8) { seconds in pointingHand.with { $0.palm.y = 0.4 - 0.7 * 0.2 * seconds } }

        #expect(mac.lastEnd == .lowered(.height))
        #expect(distance(mac.cursor.position, center) <= 10)
    }

    @Test func aCorrectionJustBeforeTheFallIsKept() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { pointingHand.moved(0.25 * smoothStep($0 / 0.2)) }
        await mac.show(pointingHand.moved(0.25), for: 0.15)
        let place = mac.cursor.position
        #expect(place.x > center.x + 30)
        await mac.show(for: 0.5) { pointingHand.moved(0.25, -2.9 * smoothStep($0 / 0.5)) }
        await mac.show(nil, for: 0.2)

        expectLowered(mac, backAt: place)
    }

    @Test func aimedMovesDownAreKept() async {
        // 900 points in 0.6 s take about 1 hand length at up to 3.2 per second.
        let mac = await SimulatedMac.pointing(
            pointingHand.moved(0, 0.5),
            cursor: SimulatedCursor(at: CGPoint(x: 864, y: 60))
        )
        await mac.show(for: 0.6) { pointingHand.moved(0, 0.5 - 1.02 * smoothStep($0 / 0.6)) }
        await mac.show(pointingHand.moved(0, -0.52), for: 0.6)

        #expect(mac.events == [.started])
        #expect(mac.cursor.position.y > 860)
    }

    @Test func aMoveDownThatEndsLowAndThenDriftsLowerIsKept() async {
        let mac = await SimulatedMac.pointing(
            pointingHand.with { $0.palm.y = 0.35 },
            cursor: SimulatedCursor(at: CGPoint(x: 864, y: 300))
        )
        await mac.show(for: 0.6) { seconds in
            pointingHand.with { $0.palm.y = 0.35 - 0.15 * smoothStep(seconds / 0.6) }
        }
        await mac.show(pointingHand.with { $0.palm.y = 0.2 }, for: 0.4)
        let place = mac.cursor.position
        await mac.show(for: 0.8) { seconds in pointingHand.with { $0.palm.y = 0.2 - 0.05 * seconds } }

        #expect(mac.lastEnd == .tooLow)
        #expect(distance(mac.cursor.position, place) < 60)
        #expect(mac.cursor.position.y > 400)
    }

    @Test func aHandThatComesDownAfterALiftOffChangesNothing() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.3) { pointingHand.moved(1.5 * $0) }
        await mac.show(pointingHand.moved(0.45), for: 0.4)
        await mac.show(pointingHand.moved(0.45).with { $0.index = 0.9 }, for: 0.15)
        #expect(mac.lastEnd == .bent)
        let place = mac.cursor.position
        await mac.show(for: 0.4) { seconds in pointingHand.moved(0.45, -5 * seconds).with { $0.index = 0.9 } }
        await mac.show(nil, for: 0.3)

        #expect(mac.cursor.position == place)
    }

    @Test func aFallThatSlowsAndThenDisappearsIsStillAFall() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.5) { pointingHand.moved(0, -1.4 * smoothStep($0 / 0.5)) }
        await mac.show(nil, for: 0.3)

        expectLowered(mac, backAt: center)
    }

    @Test func aHandThatFallsWhileTheFingerBendsGoesBack() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.3) { pointingHand.moved(1.2 * $0) }
        await mac.show(pointingHand.moved(0.36), for: 0.4)
        let place = mac.cursor.position
        await mac.show(for: 0.3) { seconds in
            pointingHand.moved(0.36, -20 * seconds * seconds).with { $0.index = seconds > 0.12 ? 1.1 : 1.35 }
        }

        expectLowered(mac, backAt: place)
    }

    @Test(arguments: [2, 3, 4])
    func aHandThatReappearsFarBelowGoesBackToWhereItWasLast(_ missingPictures: Int) async {
        let mac = await SimulatedMac.pointing(
            pointingHand.moved(0, 0.8),
            cursor: SimulatedCursor(at: CGPoint(x: 864, y: 200))
        )
        await mac.show(for: 0.7) { pointingHand.moved(0, 0.8 - 0.8 * smoothStep($0 / 0.7)) }
        await mac.show(pointingHand, for: 1.5)
        let place = mac.cursor.position
        #expect(place.y > 400)
        for _ in 0..<missingPictures { await mac.show(nil) }
        await mac.show(pointingHand.moved(0, -1.5))

        expectLowered(mac, backAt: place)
    }

    /// The hand blurs, two joints of the palm are not seen, and the palm is found again far down and to the side.
    @Test func aBlurredFallThatGoesToTheSideStillGoesBack() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.12) { pointingHand.moved(0, -1.5 * $0) }
        await mac.show(pointingHand.moved(0.1, -0.35).with { $0.hidden = [.wrist, .indexMCP] })
        #expect(mac.isPointing)
        await mac.show(pointingHand.moved(0.75, -0.8).with { $0.hidden = [.wrist, .indexMCP] })
        #expect(mac.lastEnd == .lowered(.jump))
        await mac.show(nil, for: 0.2)

        #expect(distance(mac.cursor.position, center) <= 10)
    }

    @Test func aPalmThatIsHiddenBeforeTheFingertipStillFell() async throws {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.4) { pointingHand.moved(0, -2 * $0) }
        await mac.show(for: 0.2) { seconds in
            pointingHand.moved(0, -0.8 - 2 * seconds).with { $0.hidden = [.middleMCP, .wrist] }
        }
        let hiddenAt = mac.time
        await mac.show(nil, for: 0.2)

        #expect(mac.lastEnd == .lowered(.notSeen))
        // 0.1 s after the last picture with the fingertip, not with the palm.
        #expect((0.06...0.08).contains(try #require(mac.latestEventTime) - hiddenAt))
        #expect(distance(mac.cursor.position, center) <= 10)
    }

    @Test func aMoveDownGoesOnIfThePalmIsHiddenForOnePictureAfterTheFingertip() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.3) { pointingHand.moved(0, -$0) }
        await mac.show(for: 0.1) { seconds in pointingHand.moved(0, -0.3 - seconds).with { $0.hidden = [.indexTip] } }
        await mac.show(nil)
        await mac.show(pointingHand.moved(0, -0.45), for: 0.3)

        #expect(mac.events == [.started])
    }

    /// Without a rest before the fall, the slowest moment of the last second counts, not an earlier rest.
    @Test func withoutARestTheSlowestMomentCounts() async {
        let mac = await SimulatedMac.pointing(
            pointingHand.moved(-1.5),
            cursor: SimulatedCursor(at: CGPoint(x: 100, y: 500))
        )
        await mac.show(for: 0.8) { pointingHand.moved(-1.5 + 1.5 * $0) }
        await mac.show(for: 0.2) { pointingHand.moved(-0.3 + 0.6 * $0) }
        let slowPlace = mac.cursor.position
        await mac.show(for: 0.4) { pointingHand.moved(-0.18 + 1.5 * $0) }
        await mac.show(for: 0.3) { pointingHand.moved(0.42, -14 * $0 * $0) }

        #expect(mac.wasLowered)
        #expect(distance(mac.cursor.position, slowPlace) < 40)
        #expect(mac.cursor.position.x > 300)
    }
}
