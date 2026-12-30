import CoreGraphics
import Foundation
import Testing

/// S1, S2 and T1 to T4: what takes the cursor away from the finger.
struct PointingInterruptionTests {
    private let center = SimulatedCursor.screenCenter

    // MARK: Typing and pausing

    @Test func aKeystrokeStopsPointingForOneAndAHalfSeconds() async throws {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.3) { pointingHand.moved($0) }
        let place = mac.cursor.position
        await mac.pressKey()
        let pressedAt = mac.now
        #expect(mac.lastEnd == .keystroke)
        await mac.show(for: 1.3) { pointingHand.moved(0.3 + 0.3 * $0) }
        #expect(distance(mac.cursor.position, place) < 1)
        #expect(!mac.isPointing)

        await mac.show(pointingHand.moved(0.7), for: 0.8)
        #expect(mac.isPointing)
        #expect(try #require(mac.latestEventTime) > pressedAt + 1.4)
    }

    @Test func aKeystrokeWhileTheHandFallsBringsTheCursorBack() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.3) { pointingHand.moved(0, -1.2 * $0) }
        #expect(mac.cursor.position.y > 570)
        await mac.pressKey()

        #expect(distance(mac.cursor.position, center) < 10)
    }

    @Test(arguments: [EngineEvent.trackingDisabled, .interruptionBegan, .appContextChanged(areGesturesPaused: true)])
    func trackingOffAnInterruptionOrACodingAppStopsTheCursor(_ event: EngineEvent) async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { pointingHand.moved($0) }
        await mac.handle(event)
        #expect(mac.lastEnd == .stopped)
        let sentCount = mac.cursor.sent.count
        await mac.show(for: 0.8) { pointingHand.moved(0.2 + $0) }

        #expect(mac.cursor.sent.count == sentCount)
        #expect(mac.startCount == 1)
    }

    // MARK: The trackpad

    @Test func theTrackpadStopsTheFingerUntilOneSecondLater() async {
        let mac = await SimulatedMac.pointing(pointingHand.moved(-1))
        await mac.show(for: 0.3) { pointingHand.moved(-1 + 0.8 * $0) }
        mac.trackpad.add(.moved(points: 10), at: mac.now)
        mac.cursor.place(at: CGPoint(x: 300, y: 300))
        let sentCount = mac.cursor.sent.count
        await mac.show(for: 0.9) { pointingHand.moved(-0.76 + 0.8 * $0) }
        #expect(mac.cursor.sent.count == sentCount)

        await mac.show(for: 0.5) { pointingHand.moved(-0.04 + 0.8 * $0) }
        #expect(mac.events == [.started])
        #expect((320...420).contains(mac.cursor.position.x))
    }

    @Test func aHandThatFallsAfterTheTrackpadWasTouchedLeavesTheCursor() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.1) { pointingHand.moved(0, -8 * $0 * $0) }
        mac.trackpad.add(.pressed(button: 0), at: mac.now)
        mac.cursor.place(at: CGPoint(x: 10, y: 10))
        await mac.show(for: 0.3) { pointingHand.moved(0, -0.08 - 4 * $0) }

        #expect(mac.wasLowered)
        #expect(mac.cursor.position == CGPoint(x: 10, y: 10))
    }

    /// The rest before the press no longer counts, because the cursor went on from another place after it.
    @Test func aHandThatFallsAfterAPressGoesBackToAPlaceSinceThePress() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.2) { pointingHand.moved($0) }
        mac.trackpad.add(.pressed(button: 0), at: mac.now)
        mac.trackpad.add(.released(button: 0), at: mac.now)
        await mac.show(for: 0.2) { pointingHand.moved(0.2 + $0) }
        await mac.show(for: 0.3) { pointingHand.moved(0.4 + $0, -14 * $0 * $0) }

        #expect(mac.wasLowered)
        #expect(mac.cursor.position.x > center.x + 20)
        #expect(abs(mac.cursor.position.y - center.y) <= 10)
    }

    /// A tipped finger that bends goes back to before the tip. That place no longer counts after a press.
    @Test func aFingerThatBendsAfterAPressDoesNotGoBackToBeforeIt() async {
        let fingerUp = pointingHand.with { $0.straightFinger = SIMD2(0, 1) }
        let tipped = fingerUp.with { $0.straightFinger = SIMD2(0.35, -0.3) }
        let mac = await SimulatedMac.pointing(fingerUp)
        await mac.show(for: 0.2) { seconds in
            fingerUp.with { $0.straightFinger = SIMD2(0.35, -1.3) * smoothStep(seconds / 0.2) + SIMD2(0, 1) }
        }
        let place = mac.cursor.position
        #expect(place.y > center.y + 100)
        mac.trackpad.add(.pressed(button: 0), at: mac.now)
        mac.trackpad.add(.released(button: 0), at: mac.now)
        await mac.show(tipped, for: 0.1)
        await mac.show(tipped.with { $0.fold = 1 }, for: 0.2)

        #expect(mac.lastEnd == .bent)
        #expect(distance(mac.cursor.position, place) < 20)
    }

    @Test func aHeldButtonKeepsTheCursor() async {
        let mac = await SimulatedMac.pointing()
        mac.trackpad.add(.pressed(button: 0), at: mac.now)
        await mac.show(for: 3) { pointingHand.moved(0.3 * $0) }

        #expect(mac.cursor.sent.isEmpty)
    }

    @Test(arguments: [PointerMonitorError.notPermitted, .turnedOffBySystem, .notWatching])
    func withoutAViewOfTheTrackpadTheCursorNeverMoves(_ error: PointerMonitorError) async {
        let mac = SimulatedMac(trackpad: SimulatedTrackpad(error: error))
        await mac.show(for: 3) { pointingHand.moved(0.3 * $0) }

        #expect(mac.isPointing)
        #expect(mac.cursor.sent.isEmpty)
    }
}
