import CoreGraphics
import Foundation
import Synchronization
import Testing

/// Where a tap clicks (K3), and that nothing moves meanwhile (K4).
struct ClickPlaceTests {
    /// The thumb drags the fingertip to the side by this much, in hand lengths.
    private static let drag = 0.12

    private static func dragFingertip(_ share: Double, _ hand: inout SimulatedHand) {
        hand.indexTipOffset.x += drag * smoothStep(share * 2)
    }

    /// Has pointed for long enough to tap.
    private func pointingMac() async -> SimulatedMac {
        let mac = await SimulatedMac.pointing()
        await mac.show(pointingHand, for: 0.5)
        return mac
    }

    @Test func theCursorStepsBackForTheClickAndGoesOnFromThere() async throws {
        let mac = await pointingMac()
        let aimedPlace = mac.cursor.position
        await mac.tapKnuckle(Self.dragFingertip)
        let place = try #require(mac.clicks.places.first)
        #expect(mac.clicks.places.count == 1)
        #expect(distance(place, aimedPlace) < 1)
        #expect(mac.cursor.sent.contains { distance($0.position, aimedPlace) > 10 })

        let draggedHand = pointingHand.with { $0.indexTipOffset.x += Self.drag }
        await mac.show(draggedHand, for: 0.5)
        let placeBefore = mac.cursor.position
        await mac.show(for: 0.5) { draggedHand.moved(0.5 * smoothStep($0 / 0.5)) }
        #expect(mac.cursor.position.x - placeBefore.x > 100)
        #expect(mac.events == [.started])
    }

    /// F14 goes back to where the cursor was before the hand fell. If that was during the tap, it is the place of the
    /// click.
    @Test func aHandThatFallsRightAfterTheClickLeavesTheCursorThere() async throws {
        let mac = await pointingMac()
        await mac.tapKnuckle(Self.dragFingertip)
        let place = try #require(mac.clicks.places.first)
        let draggedHand = pointingHand.with { $0.indexTipOffset.x += Self.drag }
        await mac.show(for: 0.4) { draggedHand.moved(0, -8 * $0 * $0) }
        await mac.show(nil, for: 0.3)

        #expect(mac.wasLowered)
        #expect(distance(mac.cursor.position, place) < 2)
    }

    @Test func placesFromDuringTheTapAreForgotten() {
        var motion = CursorMotion(config: PointingConfig())
        func move(inPicture number: Int) {
            motion.follow(SIMD2(10, 0), pictureTime: Double(number) / 30)
            _ = motion.advance(bySeconds: 1.0 / 30)
        }
        motion.begin(at: CGPoint(x: 500, y: 500), within: SimulatedCursor.screen)
        for number in 1...9 { move(inPicture: number) }
        #expect(motion.hold(atPictureTime: 5.0 / 30)?.position.x == 550)
        motion.letGo()
        move(inPicture: 10)
        #expect(motion.goBack(toPictureTime: 8.0 / 30)?.position.x == 550)
    }

    /// Whatever happens while the button is down, the cursor stays and the release comes. Without an event, F13 or F14
    /// goes back.
    @Test(arguments: [
        EngineEvent.trackingDisabled, .keystroke(at: Date(timeIntervalSinceReferenceDate: 101)), .interruptionBegan, nil
    ])
    func nothingMovesTheCursorWhileTheButtonIsDown(_ event: EngineEvent?) async {
        let mac = await pointingMac()
        let aimedPlace = mac.cursor.position
        let (cursor, animator, engine, time) = (mac.cursor, mac.animator, mac.engine, mac.now)
        let movementCount = Mutex<Int?>(nil)
        mac.clicks.setWhileDown {
            let countBefore = cursor.sent.count
            _ = animator.follow(SIMD2(300, 0), hostTime: time)
            _ = animator.advance(bySeconds: 0.01)
            if let event {
                await engine.handle(event)
            } else {
                animator.goBack(toHostTime: time)
            }
            _ = animator.advance(bySeconds: 0.01)
            movementCount.withLock { $0 = cursor.sent.count - countBefore }
        }
        await mac.tapKnuckle(Self.dragFingertip)

        #expect(movementCount.withLock { $0 } == 0)
        #expect(mac.clicks.places.count == 1)
        #expect(mac.clicks.releaseCount == 1)
        #expect(distance(mac.cursor.position, aimedPlace) < 1)
        #expect(mac.isPointing == (event == nil))
    }
}
