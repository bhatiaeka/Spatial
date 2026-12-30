import CoreGraphics
import Foundation
import Testing

/// F1 to F6: when pointing starts.
struct PointingStartTests {
    @Test func startsOnceTheHandHasBeenUpFor200Milliseconds() async throws {
        let mac = SimulatedMac()
        await mac.show(pointingHand, for: 0.6)

        #expect(mac.events == [.started])
        #expect((0.19...0.24).contains(try #require(mac.latestEventTime) - 100))
        #expect(mac.cursor.sent.isEmpty)
        #expect(await mac.engine.state == .activeContinuous(.point))
    }

    @Test(arguments: [
        pointingHand.with { $0.middle = 1.3 }, pointingHand.with { $0.ring = 1.1 },
        pointingHand.with { $0.little = 1.1 }, pointingHand.with { $0.index = 1.2 },
        pointingHand.with { $0.thumb = SIMD2(-1, 0.2) }, pointingHand.with { $0.hidden = [.thumbTip] },
        pointingHand.with { $0.thumb = SIMD2(0, 0.6) },
        pointingHand.with { $0.hidden = [.middleTip] }, pointingHand.with { $0.palm.y = 0.22 },
        pointingHand.with { $0.palm.x = 0.1 }, pointingHand.with { $0.length = 0.12 }
    ])
    func anotherPoseOrPlaceDoesNotStart(_ hand: SimulatedHand) async {
        let mac = SimulatedMac()
        await mac.show(hand, for: 1)

        #expect(mac.events.isEmpty)
    }

    @Test func aThumbThatIsMissingAtFirstIsEnoughLater() async {
        let mac = SimulatedMac()
        await mac.show(pointingHand.with { $0.hidden = [.thumbTip] }, for: 0.3)
        #expect(mac.events.isEmpty)
        await mac.show(pointingHand, for: 0.07)

        #expect(mac.isPointing)
    }

    @Test func raisingTheHandDoesNotMoveTheCursor() async {
        let mac = SimulatedMac()
        await mac.show(for: 0.8) { pointingHand.moved(0, -1.5 + 1.5 * smoothStep($0 / 0.8)) }
        await mac.show(pointingHand, for: 0.4)

        #expect(mac.isPointing)
        #expect(distance(mac.cursor.position, SimulatedCursor.screenCenter) < 30)
    }

    /// In hand lengths per second.
    @Test(arguments: [0.45, -0.75])
    func aHandThatStillRisesOrFallsDoesNotStart(_ speed: Double) async {
        let mac = SimulatedMac()
        await mac.show(for: 1) { pointingHand.moved(0, -speed / 2 + speed * $0) }

        #expect(mac.events.isEmpty)
    }

    @Test func goesOnQuicklyAfterALiftOff() async throws {
        let mac = await SimulatedMac.pointing()
        await mac.show(pointingHand.with { $0.index = 1.0 }, for: 0.3)
        #expect(mac.lastEnd == .bent)
        let straightAt = mac.time
        await mac.show(pointingHand, for: 0.3)

        #expect(mac.isPointing)
        // 0.06 s of the pose, and the smoothing until the finger counts as straight.
        #expect(try #require(mac.latestEventTime) - straightAt < 0.17)
    }

    @Test func aScrollSincePointingEndedTakesTheQuickStartAway() async throws {
        var secondsToStart: [TimeInterval] = []
        for hasScrolled in [false, true] {
            let camera = SimulatedMac()
            var pointing = PointingRecognizer(config: PointingConfig(), cursor: camera.animator)
            _ = try #require(secondsUntilStart(of: &pointing, with: pointingHand, camera))
            pointing.end(.stopped, at: camera.time)
            _ = try #require(secondsUntilStart(of: &pointing, with: pointingHand, camera))
            for _ in 0..<10 where pointing.isPointing {
                _ = show(pointingHand.with { $0.index = 1.0 }, to: &pointing, camera)
            }
            try #require(!pointing.isPointing)
            if hasScrolled { pointing.end(.scroll, at: camera.time) }
            secondsToStart.append(try #require(secondsUntilStart(of: &pointing, with: pointingHand, camera)))
        }

        #expect(secondsToStart[0] < 0.17)
        #expect((0.08...0.12).contains(secondsToStart[1] - secondsToStart[0]))
    }

    private func show(_ hand: SimulatedHand, to pointing: inout PointingRecognizer, _ camera: SimulatedMac) -> Bool {
        let hasStarted = pointing.update(
            with: camera.picture(of: hand),
            isHandInActiveZone: true,
            isHandReady: true,
            isScrollingOrZooming: false
        )
        camera.pauseCamera(for: SimulatedMac.secondsPerPicture)
        return hasStarted
    }

    private func secondsUntilStart(
        of pointing: inout PointingRecognizer,
        with hand: SimulatedHand,
        _ camera: SimulatedMac
    ) -> TimeInterval? {
        let start = camera.time
        while camera.time < start + 1 {
            let time = camera.time
            if show(hand, to: &pointing, camera) { return time - start }
        }
        return nil
    }

    // MARK: Holding the pose

    /// `hand` gets the number of the picture. `nil` if pointing has not started within a second.
    private func secondsToHold(
        isInActiveZone: Bool = true,
        isScrolling: Bool = false,
        _ hand: (Int) -> SimulatedHand?
    ) -> TimeInterval? {
        let camera = SimulatedMac()
        let situation = PointingEntry.HandSituation(
            isInActiveZone: isInActiveZone,
            isReady: true,
            isScrollingOrZooming: isScrolling,
            isPointingAgain: false
        )
        var entry = PointingEntry(config: PointingConfig())
        for number in 0..<30 {
            let picture = camera.picture(of: hand(number))
            if entry.handSizeToStart(with: picture, in: situation) != nil { return picture.hostTime - 100 }
            entry.rememberPalm(in: picture)
            camera.pauseCamera(for: SimulatedMac.secondsPerPicture)
        }
        return nil
    }

    /// Between two swipes to the side the hand can be ready, but below the zone.
    @Test(arguments: [true, false])
    func onlyAHandInTheActiveZoneStarts(_ isInActiveZone: Bool) {
        #expect((secondsToHold(isInActiveZone: isInActiveZone) { _ in pointingHand } != nil) == isInActiveZone)
    }

    /// The hand is gone, or a finger looks different.
    @Test(arguments: [nil, pointingHand.with { $0.hidden = [.middleTip] }])
    func aWrongPictureBreaksTheHoldOnlyInAScroll(_ wrong: SimulatedHand?) {
        #expect(secondsToHold { $0 % 4 == 3 ? wrong : pointingHand } == secondsToHold { _ in pointingHand })
        #expect(secondsToHold(isScrolling: true) { _ in pointingHand } != nil)
        #expect(secondsToHold(isScrolling: true) { $0 % 4 == 3 ? wrong : pointingHand } == nil)
    }

    @Test func aFallingHandDoesNotStartAgain() async {
        let mac = await SimulatedMac.pointing(pointingHand.moved(0, 1))
        await mac.show(for: 0.7) { pointingHand.moved(0, 1 - 3.8 * $0) }

        #expect(mac.wasLowered)
        #expect(mac.startCount == 1)
    }

    @Test func oneBlurredPictureAtTheStartDoesNotChangeTheCursorsSpeed() async {
        var ways: [Double] = []
        for lengthInLastPicture in [0.2, 0.26] {
            let mac = SimulatedMac()
            while !mac.isPointing, mac.time < 101 {
                // Pointing starts with the seventh picture.
                let isLast = mac.time > 100 + 5.5 * SimulatedMac.secondsPerPicture
                await mac.show(pointingHand.with { $0.length = isLast ? lengthInLastPicture : 0.2 })
            }
            await mac.show(pointingHand, for: 0.3)
            let start = mac.cursor.position.x
            await mac.show(for: 0.5) { pointingHand.moved($0) }
            ways.append(mac.cursor.position.x - start)
        }

        #expect(ways[0] > 60)
        #expect(abs(ways[1] / ways[0] - 1) < 0.02)
    }

    @Test func aHandInMotionStartsPointingFromWhereItIs() async {
        let mac = SimulatedMac()
        await mac.show(for: 0.6) { pointingHand.moved(-0.5 + $0) }

        #expect(mac.isPointing)
        #expect(mac.cursor.position.x > SimulatedCursor.screenCenter.x)
    }
}
