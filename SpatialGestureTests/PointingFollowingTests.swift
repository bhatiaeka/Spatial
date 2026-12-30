import CoreGraphics
import Foundation
import Testing

/// F8 to F11 and F15: how the cursor follows, and what does not stop it. Speeds in hand lengths per second.
struct PointingFollowingTests {
    private let center = SimulatedCursor.screenCenter

    @Test(arguments: [(1.0, 0.0), (-1, 0), (0, 1), (0, -1)])
    func goesWhereTheHandGoes(_ x: Double, _ y: Double) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 1) { pointingHand.moved(x * 0.5 * $0, y * 0.5 * $0) }

        let way = SIMD2(mac.cursor.position.x - center.x, mac.cursor.position.y - center.y)
        #expect(mac.isPointing)
        #expect(way.x * x - way.y * y > 60)
        #expect(abs(way.x * y) + abs(way.y * x) < 5)
    }

    @Test(arguments: [0.5, 2.3, 3.4])
    func fasterMovesGoFurther(_ speed: Double) async {
        let seconds = 1.2 / speed
        let mac = await SimulatedMac.pointing(pointingHand.moved(-0.6))
        await mac.show(for: seconds) { pointingHand.moved(-0.6 + speed * $0) }
        await mac.show(pointingHand.moved(0.6), for: 0.4)

        let expected = min(1.2 * PointingConfig().pointsPerHandLength(at: speed), 1727 - center.x)
        #expect(abs(mac.cursor.position.x - center.x - expected) < expected * 0.25)
    }

    @Test func slowSpeedIsPreciseAndTopSpeedIsFar() {
        let config = PointingConfig()
        #expect((145...160).contains(config.pointsPerHandLength(at: 0)))
        #expect((765...775).contains(config.pointsPerHandLength(at: 2.3)))
        #expect((1390...1400).contains(config.pointsPerHandLength(at: 6)))
    }

    @Test func neverMovesPastItsTargetAndStopsWithTheFinger() async {
        let cursor = SimulatedCursor(at: CGPoint(x: 100, y: 500))
        let mac = await SimulatedMac.pointing(pointingHand.moved(-0.6), cursor: cursor)
        await mac.show(for: 0.5) { pointingHand.moved(-0.6 + 1.2 * smoothStep($0 / 0.5)) }
        await mac.show(pointingHand.moved(0.6), for: 0.7)
        let places = cursor.sent.map(\.position.x)
        #expect(places.count > 40)
        #expect(zip(places, places.dropFirst()).allSatisfy { $0 <= $1 + 0.01 })

        await mac.show(pointingHand.moved(0.6), for: 0.3)
        #expect(cursor.sent.dropFirst(places.count).allSatisfy { distance($0.position, cursor.position) < 1 })
    }

    @Test func aStillHandHardlyMovesTheCursor() async {
        let mac = await SimulatedMac.pointing()
        mac.noise = 0.0005
        var places: [CGPoint] = []
        for _ in 0..<150 {
            await mac.show(pointingHand)
            places.append(mac.cursor.position)
        }

        // How far it gets within 20 pictures, which is 0.7 s.
        let wander = places.indices.dropLast(20).map { first in
            places[first...(first + 20)].map { distance($0, places[first]) }.max() ?? 0
        }.sorted()
        #expect(mac.isPointing)
        #expect(wander[wander.count * 9 / 10] <= 10)
    }

    // MARK: F9

    @Test func pointingDownGoesOnWhileTheHandIsTilted() async {
        let upright = pointingHand.with { $0.palm.y = 0.45 }
        let tilted = upright.with { ($0.length, $0.index, $0.middle) = (0.13, 1.05, 1.2) }
        let mac = await SimulatedMac.pointing(upright)
        await mac.show(for: 0.2) { seconds in
            upright.with { ($0.length, $0.index) = (0.2 - 0.07 * seconds / 0.2, 1.35 - 0.3 * seconds / 0.2) }
        }
        await mac.show(tilted, for: 0.8)
        #expect(mac.isPointing)

        let before = mac.cursor.position.x
        await mac.show(for: 0.5) { seconds in tilted.with { $0.palm.x += 0.1 * seconds } }
        #expect(mac.cursor.position.x > before + 20)

        await mac.show(tilted, for: 2)
        #expect(!mac.isPointing)
    }

    /// The thumb rests. In a picture of a tilted hand it looks closer to the fingertip.
    @Test func aThumbThatLooksCloseInATiltedHandDoesNotStopTheCursor() async {
        let upright = pointingHand.with { $0.thumb = SIMD2(-0.2, 0.35) }
        let tilted = upright.with { ($0.length, $0.index) = (0.13, 1.05) }
        let mac = await SimulatedMac.pointing(upright)
        await mac.show(tilted, for: 0.3)
        let before = mac.cursor.position.x
        await mac.show(for: 0.5) { seconds in tilted.with { $0.palm.x += 0.1 * seconds } }

        #expect(mac.events == [.started])
        #expect(mac.cursor.position.x > before + 20)
    }

    @Test func aHandCanTiltFurtherAfterItStayedTiltedForLong() {
        var tilt = HandTilt(config: PointingConfig(), handLength: 0.2, at: 0)
        var time = 0.0
        func isTilted(handLength: Double, after seconds: Double) -> Bool {
            var isTilted = false
            for _ in 0..<Int(seconds * 30) {
                time += 1.0 / 30
                isTilted = tilt.update(handLength: handLength, at: time)
            }
            return isTilted
        }

        #expect(isTilted(handLength: 0.16, after: 2.4))
        #expect(!isTilted(handLength: 0.16, after: 0.6))
        #expect(isTilted(handLength: 0.12, after: 0.5))
    }

    @Test func aHandThatLeanedBackCanLetGo() async throws {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 2) { seconds in pointingHand.with { $0.length = 0.2 * (1 - 0.1 * seconds) } }
        #expect(mac.isPointing)

        let bentAt = mac.time
        await mac.show(pointingHand.with { ($0.length, $0.index) = (0.16, 1.0) }, for: 0.4)
        #expect(mac.lastEnd == .bent)
        #expect(try #require(mac.latestEventTime) - bentAt < 0.15)
    }

    @Test func aHiddenPalmGoesOnForAWhile() async {
        let mac = await SimulatedMac.pointing()
        let hidden = pointingHand.with { $0.hidden = [.wrist, .middleMCP] }
        await mac.show(hidden, for: 2)
        #expect(mac.isPointing)

        await mac.show(hidden, for: 1)
        #expect(mac.lastEnd == .palmNotSeen)
    }

    // MARK: F10

    @Test(arguments: [(2, true), (6, false)])
    func aShortLossCountsAndALongerOneDoesNot(_ pictures: Int, _ counts: Bool) async {
        let mac = await SimulatedMac.pointing()
        for picture in 0..<pictures {
            await mac.show(pointingHand.moved(0.05 * Double(picture)).with { $0.hidden = [.indexTip] })
        }
        await mac.show(pointingHand.moved(0.05 * Double(pictures)), for: 0.4)

        #expect(mac.isPointing)
        #expect(mac.startCount == 1)
        #expect((mac.cursor.position.x - center.x > 10) == counts)
    }

    @Test func aLongLossEnds() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(pointingHand.with { $0.hidden = [.indexTip] }, for: 0.5)

        #expect(mac.lastEnd == .notSeen)
    }

    @Test func aCameraThatPausedEndsPointing() async {
        let mac = await SimulatedMac.pointing()
        mac.pauseCamera(for: 0.6)
        await mac.show(pointingHand.moved(0.3))

        #expect(mac.lastEnd == .notSeen)
        #expect(distance(mac.cursor.position, center) < 1)
    }

    @Test func aHandThatLeavesAtTheSideLeavesTheCursor() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.5) { pointingHand.moved(3 * $0) }
        let place = mac.cursor.position
        await mac.show(nil, for: 0.6)

        #expect(mac.lastEnd == .notSeen)
        #expect(distance(mac.cursor.position, place) < 60)
        #expect(mac.cursor.position.x > center.x + 500)
    }

    // MARK: F11

    @Test func stopsAtTheEdgesOfItsDisplayAlsoWithNegativePlaces() async {
        let left = CGRect(x: -1920, y: -200, width: 1920, height: 1080)
        let cursor = SimulatedCursor(at: CGPoint(x: -100, y: 0), displays: [SimulatedCursor.screen, left])
        let mac = await SimulatedMac.pointing(pointingHand.moved(-0.8), cursor: cursor)
        await mac.show(for: 0.5) { pointingHand.moved(-0.8 + 3 * $0) }
        #expect(cursor.position.x == -1)

        await mac.show(for: 0.4) { pointingHand.moved(0.7 - 0.5 * $0) }
        #expect(cursor.position.x < -5)

        await mac.show(for: 0.5) { pointingHand.moved(0.5, 3 * $0) }
        #expect(cursor.position.y == -200)
    }

    // MARK: F15

    /// In hand lengths to the side.
    @Test(arguments: [0.55, 0.7, 0.8, 1.5])
    func aHandNextToTheFirstIsAnotherHand(_ aside: Double) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(pointingHand.moved(aside))
        #expect(mac.lastEnd == .otherHand)

        await mac.show(pointingHand.moved(aside), for: 0.05)
        #expect(distance(mac.cursor.position, center) < 1)
    }

    /// In hand lengths. The camera skipped a picture in between.
    @Test(arguments: [(0.8, true), (1.2, false)])
    func aHandMayMoveTwiceAsFarOverASkippedPicture(_ way: Double, _ isSameHand: Bool) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(nil)
        await mac.show(pointingHand.moved(way))

        #expect(mac.lastEnd == (isSameHand ? nil : .otherHand))
    }

    /// Its own jump must not count as falling.
    @Test(arguments: [0.05, 0.2, 0.5])
    func aSlightlyLowerHandNextToTheFirstIsAnotherHand(_ lower: Double) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.7) { pointingHand.moved(0.5 * smoothStep($0 / 0.7)) }
        await mac.show(pointingHand.moved(0.5), for: 0.2)
        let place = mac.cursor.position
        await mac.show(pointingHand.moved(1.3, -lower), for: 0.05)

        #expect(mac.lastEnd == .otherHand)
        #expect(distance(mac.cursor.position, place) < 1)
    }
}
