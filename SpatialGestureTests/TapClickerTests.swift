import CoreGraphics
import Foundation
import Testing

/// When a finished tap clicks, and when it does nothing (K5 to K7).
struct TapClickerTests {
    /// Has pointed for long enough to tap.
    private func pointingMac(trackpad: SimulatedTrackpad = SimulatedTrackpad()) async -> SimulatedMac {
        let mac = SimulatedMac(trackpad: trackpad)
        await mac.show(pointingHand, for: 1)
        return mac
    }

    /// With the real engine, taps neither zoom nor end pointing. A thumb that swings out first zooms instead.
    @Test func tapsClickWithoutZooming() async {
        let mac = await pointingMac()
        for _ in 0..<2 {
            await mac.tapKnuckle()
            await mac.show(pointingHand, for: 0.8)
        }
        #expect(mac.clicks.places.count == 2)
        #expect(mac.zooms.logFactors.isEmpty)
        #expect(mac.events == [.started])

        await mac.show(for: 0.1) { time in pointingHand.with { $0.thumb.x -= 9.5 * time } }
        await mac.show(pointingHand.with { $0.thumb.x -= 0.95 }, for: 0.27)
        await mac.show(for: 0.27) { time in
            pointingHand.with { $0.thumb = ($0.thumb - SIMD2(0.95, 0)) * (1 - 0.9 * sin(.pi * time / 0.27)) }
        }
        #expect(mac.events.contains(.ended(.zoom)))
        await mac.show(pointingHand, for: 1.5)
        #expect(mac.clicks.places.count == 2)
    }

    /// K2 with the real engine. Pointing starts again soon after the scroll, long enough before the first tap.
    @Test func aTapSoonAfterAScrollDoesNotClick() async {
        let mac = await pointingMac()
        let scrollingHand = pointingHand.with { $0.middle = 1.35 }
        await mac.show(for: 0.6) { scrollingHand.moved(0, 0.5 * smoothStep($0 / 0.6)) }
        #expect(mac.events.contains(.ended(.scroll)))
        await mac.show(pointingHand.moved(0, 0.5), for: 1)
        #expect(mac.isPointing)
        await mac.tapKnuckle(with: pointingHand.moved(0, 0.5))
        #expect(mac.clicks.places.isEmpty)

        await mac.show(pointingHand.moved(0, 0.5), for: 1)
        await mac.tapKnuckle(with: pointingHand.moved(0, 0.5))
        #expect(mac.clicks.places.count == 1)
    }

    // MARK: K5

    /// From tap to tap 0.37, 0.37 and 0.47 s. The second does nothing, and does not start the pause again.
    @Test func thereIsAShortPauseAfterAClick() async {
        let mac = await pointingMac()
        var clickCounts: [Int] = []
        for restSeconds in [0.1, 0.1, 0.2, 0] {
            await mac.tapKnuckle()
            clickCounts.append(mac.clicks.places.count)
            await mac.show(pointingHand, for: restSeconds)
        }

        #expect(clickCounts == [1, 1, 2, 3])
    }

    // MARK: K6

    @Test(arguments: [
        (PointerUse.Input.moved(points: 30), 0.4, 0), (.moved(points: 30), 1.5, 1), (.pressed(button: 0), 1.5, 0)
    ])
    func theTrackpadWins(_ input: PointerUse.Input, _ secondsBefore: TimeInterval, _ clickCount: Int) async {
        let mac = await pointingMac()
        mac.trackpad.add(input, at: mac.now)
        await mac.show(pointingHand, for: secondsBefore)
        await mac.tapKnuckle()

        #expect(mac.clicks.places.count == clickCount)
    }

    /// A short press that hardly moved the cursor leaves no waiting time (T2), but counts here all the same.
    @Test(arguments: [1, 2], [[PointerUse.Input.moved(points: 30)], [.pressed(button: 0), .released(button: 0)]])
    func theTrackpadWinsAlsoRightBeforeThePress(_ question: Int, _ inputs: [PointerUse.Input]) async {
        let mac = await pointingMac()
        let (trackpad, time) = (mac.trackpad, mac.now)
        mac.windows.during(question: question) {
            for input in inputs { trackpad.add(input, at: time) }
        }
        await mac.tapKnuckle()

        #expect(mac.clicks.places.isEmpty)
        #expect(mac.windows.questionCount == question)
    }

    /// Then nobody knows whether the trackpad is in use (T4).
    @Test(arguments: [1, 2]) func aTrackpadThatCannotBeSeenAnyMorePreventsTheClick(_ question: Int) async {
        let mac = await pointingMac()
        let trackpad = mac.trackpad
        mac.windows.during(question: question) { trackpad.stop() }
        await mac.tapKnuckle()

        #expect(mac.clicks.places.isEmpty)
        #expect(mac.windows.questionCount == question)
    }

    @Test(arguments: [1, 2]) func pointingThatEndsRightBeforeThePressPreventsTheClick(_ question: Int) async {
        let mac = await pointingMac()
        let engine = mac.engine
        mac.windows.during(question: question) {
            await engine.handle(.keystroke(at: Date(timeIntervalSinceReferenceDate: 101)))
        }
        await mac.tapKnuckle()

        #expect(mac.clicks.places.isEmpty)
        #expect(mac.windows.questionCount == question)
    }

    // MARK: K7

    @Test(arguments: [(1.2, 0), (3, 1)])
    func typingPreventsClicksForAMoment(_ secondsBefore: TimeInterval, _ clickCount: Int) async {
        let mac = await pointingMac()
        await mac.pressKey()
        await mac.show(pointingHand, for: secondsBefore)
        await mac.tapKnuckle()

        #expect(mac.clicks.places.count == clickCount)
    }

    @Test(arguments: [EngineEvent.trackingDisabled, .appContextChanged(areGesturesPaused: true)])
    func pausedGesturesDoNotClick(_ event: EngineEvent) async {
        let mac = await pointingMac()
        await mac.handle(event)
        await mac.show(pointingHand, for: 1)
        await mac.tapKnuckle()

        #expect(mac.clicks.places.isEmpty)
    }

    @Test func aBlockedCursorDoesNotClick() async {
        let mac = await pointingMac()
        let hand = pointingHand.moved(0.6)
        mac.cursor.setBlocked(true)
        await mac.show(for: 0.8) { pointingHand.moved(0.6 * smoothStep($0 / 0.8)) }
        await mac.show(hand, for: 0.6)
        await mac.tapKnuckle(with: hand)
        #expect(mac.animator.isBlocked)
        #expect(mac.clicks.places.isEmpty)
        #expect(mac.windows.questionCount == 0)
    }

    @Test(arguments: [(WindowOwner.otherApp, false, 1), (.codingApp, false, 0), (.codingApp, true, 1), (nil, true, 0)])
    func theWindowUnderTheCursorDecides(
        _ owner: WindowOwner?,
        _ areCodingAppsAllowed: Bool,
        _ clickCount: Int
    ) async {
        let mac = await pointingMac()
        mac.windows.setOwner(owner)
        mac.clicker.setCodingAppsAllowed(areCodingAppsAllowed)
        let placeBefore = mac.cursor.position
        await mac.tapKnuckle()

        #expect(mac.clicks.places.count == clickCount)
        #expect(distance(mac.cursor.position, placeBefore) < 1)
    }

    @Test func aCodingAppThatComesUpMeanwhileIsNotClicked() async {
        let mac = await pointingMac()
        let windows = mac.windows
        windows.during(question: 2) { windows.setOwner(.codingApp) }
        await mac.tapKnuckle()

        #expect(mac.clicks.places.isEmpty)
        #expect(windows.questionCount == 2)
    }

    /// The camera has already taken 0.1 s.
    @Test(arguments: [1, 2], [(0.35, 1), (0.45, 0)])
    func aClickThatComesTooLateIsLeftOut(
        _ question: Int,
        _ delay: (seconds: TimeInterval, clickCount: Int)
    ) async {
        let mac = await pointingMac()
        let clock = mac.clock
        mac.windows.during(question: question) { clock.time += delay.seconds }
        await mac.tapKnuckle()

        #expect(mac.clicks.places.count == delay.clickCount)
        #expect(mac.windows.questionCount == (delay.clickCount == 1 ? 2 : question))
    }

    // MARK: A click that macOS cannot make

    /// It does not start the pause of K5.
    @Test func aFailedClickIsRememberedUntilOneSucceeds() async {
        let mac = await pointingMac()
        mac.clicks.setBroken(true)
        await mac.tapKnuckle()
        #expect(mac.clicker.hasLatestClickFailed)

        mac.clicks.setBroken(false)
        await mac.show(pointingHand, for: 0.1)
        await mac.tapKnuckle()
        #expect(!mac.clicker.hasLatestClickFailed)
        #expect(mac.clicks.places.count == 1)
        #expect(mac.isPointing)
    }
}

/// Points at one place after the other and taps there, with a hand that trembles and moves like an arm.
struct ClickingUserTests {
    @Test(arguments: 1...6)
    func everyTapIsOneClickWhereTheUserPointed(_ seed: UInt64) async {
        let mac = SimulatedMac(seed: seed)
        var random = SeededRandom(seed: seed)
        mac.noise = 0.0007
        await mac.show(pointingHand, for: 1)
        var place = SIMD2<Double>.zero, clickCount = 0
        for number in 1...30 {
            // In hand lengths, around the middle of the picture.
            let start = place
            place = SIMD2(.random(in: -0.6...0.6, using: &random), .random(in: -0.3...0.3, using: &random))
            let way = place - start, seconds = Double.random(in: 0.5...0.9, using: &random)
            await mac.show(for: seconds) { time in
                let now = start + way * smoothStep(time / seconds)
                return pointingHand.moved(now.x, now.y)
            }
            let hand = pointingHand.moved(place.x, place.y)
            // Calm for 0.3 s before the tap, whose start may be found up to 0.35 s too early while the thumb rests.
            await mac.show(hand, for: .random(in: 0.7...1, using: &random))
            let aimedPlace = mac.cursor.position
            let isOverCodingApp = number.isMultiple(of: 3)
            mac.windows.setOwner(isOverCodingApp ? .codingApp : .otherApp)
            await mac.tapKnuckle(with: hand) { share, hand in hand.indexTipOffset.y -= 0.06 * sin(.pi * share) }
            await mac.show(hand, for: 0.5)
            clickCount += isOverCodingApp ? 0 : 1
            #expect(mac.clicks.places.count == clickCount, "tap \(number)")
            #expect(isOverCodingApp || mac.clicks.places.last.map { distance($0, aimedPlace) < 6 } == true)
        }

        #expect(mac.clicks.releaseCount == 20)
        #expect(mac.events == [.started])
        #expect(mac.scrolls.totalPixels == 0)
        #expect(mac.zooms.logFactors.isEmpty)
    }
}
