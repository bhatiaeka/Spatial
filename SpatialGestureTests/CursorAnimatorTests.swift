import CoreGraphics
import Foundation
import Testing

/// When the animator may send movement, and where it starts from.
struct CursorAnimatorTests {
    private static let refresh: TimeInterval = 1.0 / 120

    private let cursor = SimulatedCursor()
    private let trackpad = SimulatedTrackpad()
    private let clock = SimulatedClock(100)
    private let animator: CursorAnimator

    init() {
        animator = Self.makeAnimator(for: cursor, trackpad: trackpad, clock: clock)
    }

    private static func makeAnimator(
        for cursor: SimulatedCursor,
        trackpad: SimulatedTrackpad,
        clock: SimulatedClock
    ) -> CursorAnimator {
        CursorAnimator(
            config: PointingConfig(),
            injector: cursor,
            realPointer: trackpad,
            now: { clock.time },
            followsScreenRefreshes: false
        )
    }

    /// Lets the screen refresh for this long.
    private func advance(for seconds: TimeInterval) {
        for _ in 0..<Int((seconds / Self.refresh).rounded()) {
            _ = animator.advance(bySeconds: Self.refresh)
            clock.time += Self.refresh
        }
    }

    @Test func theTrackpadIsAskedBeforeEveryScreenRefresh() {
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(100, 0), hostTime: 100))
        #expect(animator.advance(bySeconds: Self.refresh))
        #expect(cursor.sent.count == 1)
        trackpad.add(.moved(points: 1), at: 100.01)
        clock.time = 100.011

        #expect(!animator.advance(bySeconds: Self.refresh))
        #expect(!animator.follow(SIMD2(100, 0), hostTime: 100.03))
        #expect(cursor.sent.count == 1)
    }

    /// A press that is over before the next check would not show in the state alone.
    @Test func aShortPressBetweenTwoChecksEndsFollowing() {
        #expect(animator.begin())
        trackpad.add(.pressed(button: 0), at: 100)
        trackpad.add(.released(button: 0), at: 100.005)
        clock.time = 100.01

        #expect(!animator.follow(SIMD2(100, 0), hostTime: 100))
        #expect(animator.begin())
    }

    /// A late screen refresh must not carry the cursor further than the finger went.
    @Test func aLateRefreshEndsAtTheTarget() {
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(100, 0), hostTime: 100))
        #expect(animator.advance(bySeconds: 0.02))
        #expect(animator.advance(bySeconds: 0.05))
        #expect(cursor.position == CGPoint(x: 964, y: 558))
    }

    @Test func nothingMovesAfterStop() {
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(100, 0), hostTime: 100))
        animator.stop()
        advance(for: 0.1)

        #expect(cursor.sent.isEmpty)
    }

    @Test func goesBackInOneStepToThePlaceOfAPicture() {
        #expect(animator.begin())
        #expect(animator.follow(.zero, hostTime: 99.9))
        #expect(animator.follow(SIMD2(50, 0), hostTime: 99.933))
        #expect(animator.follow(SIMD2(0, 200), hostTime: 99.967))
        advance(for: 0.1)
        let sentCount = cursor.sent.count
        animator.goBack(toHostTime: 99.94)

        #expect(cursor.sent.count == sentCount + 1)
        #expect(cursor.position == CGPoint(x: 914, y: 558))
        #expect(!animator.advance(bySeconds: Self.refresh))
    }

    @Test func doesNotGoBackOnceTheTrackpadWasUsed() {
        #expect(animator.begin())
        #expect(animator.follow(.zero, hostTime: 99.9))
        #expect(animator.follow(SIMD2(50, 0), hostTime: 99.933))
        advance(for: 0.1)
        let sentCount = cursor.sent.count
        trackpad.add(.moved(points: 1), at: clock.time)
        animator.goBack(toHostTime: 99.9)

        #expect(cursor.sent.count == sentCount)
    }

    /// Apps that count movement instead of places must not lose any.
    @Test func wholePointsAddUpToTheWholeWay() {
        #expect(animator.begin())
        for picture in 0..<30 {
            #expect(animator.follow(SIMD2(3.37, -1.21), hostTime: clock.time - 0.1))
            advance(for: picture.isMultiple(of: 2) ? 0.025 : 0.0417)
        }
        advance(for: 0.1)

        let sum = cursor.sent.reduce(SIMD2(0, 0)) { $0 &+ $1.delta }
        #expect(abs(Double(sum.x) - 30 * 3.37) <= 1)
        #expect(abs(Double(sum.y) + 30 * 1.21) <= 1)
        #expect(distance(cursor.position, CGPoint(x: 864 + 30 * 3.37, y: 558 - 30 * 1.21)) < 0.01)
    }

    @Test func aStartRightAfterTheAppsOwnMovementGoesOnFromItsLastPlace() {
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(100, 0), hostTime: 100))
        advance(for: 0.1)
        animator.stop()
        // macOS still reports an older place.
        cursor.place(at: CGPoint(x: 5, y: 5))
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(1, 0), hostTime: clock.time))
        advance(for: 0.1)
        #expect(cursor.position == CGPoint(x: 965, y: 558))

        // Later macOS is asked.
        animator.stop()
        clock.time += 0.5
        cursor.place(at: CGPoint(x: 5, y: 5))
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(1, 0), hostTime: clock.time))
        advance(for: 0.1)
        #expect(cursor.position == CGPoint(x: 6, y: 5))
    }

    /// Its display was unplugged.
    @Test func aStartDoesNotGoOnFromAPlaceThatIsOnNoDisplayAnyMore() {
        let right = CGRect(x: 1728, y: 0, width: 1920, height: 1080)
        let cursor = SimulatedCursor(at: CGPoint(x: 2000, y: 500), displays: [SimulatedCursor.screen, right])
        let animator = Self.makeAnimator(for: cursor, trackpad: trackpad, clock: clock)
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(100, 0), hostTime: 100))
        _ = animator.advance(bySeconds: 0.1)
        #expect(cursor.position == CGPoint(x: 2100, y: 500))

        cursor.unplugDisplay(at: 1)
        cursor.place(at: SimulatedCursor.screenCenter)
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(1, 0), hostTime: 100.1))
        _ = animator.advance(bySeconds: 0.1)
        #expect(cursor.position == CGPoint(x: 865, y: 558))
    }

    @Test func aStartAfterTheTrackpadWasUsedAsksMacOS() {
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(100, 0), hostTime: 100))
        advance(for: 0.1)
        animator.stop()
        trackpad.add(.pressed(button: 0), at: clock.time)
        trackpad.add(.released(button: 0), at: clock.time)
        cursor.place(at: CGPoint(x: 5, y: 5))
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(1, 0), hostTime: clock.time))
        advance(for: 0.1)

        #expect(cursor.position == CGPoint(x: 6, y: 5))
    }

    // MARK: S4

    @Test func aCursorThatNeverMovesIsReportedAsBlockedUntilItMoves() async {
        cursor.setBlocked(true)
        let mac = await SimulatedMac.pointing(cursor: cursor)
        #expect(!mac.animator.isBlocked)
        await mac.show(for: 1) { pointingHand.moved($0) }
        #expect(mac.animator.isBlocked)

        cursor.setBlocked(false)
        await mac.show(for: 0.5) { pointingHand.moved(1 - 0.5 * $0) }
        #expect(!mac.animator.isBlocked)
    }

    @Test func aStartWhileBlockedAsksMacOSWhereTheCursorIs() {
        cursor.setBlocked(true)
        #expect(animator.begin())
        for _ in 0..<15 {
            #expect(animator.follow(SIMD2(20, 0), hostTime: clock.time - 0.1))
            advance(for: 1.0 / 30)
        }
        #expect(animator.isBlocked)
        cursor.setBlocked(false)
        #expect(animator.begin())
        #expect(animator.follow(SIMD2(1, 0), hostTime: clock.time))
        advance(for: 0.1)

        #expect(cursor.position == CGPoint(x: 865, y: 558))
    }

    @Test func aBlockInTheMiddleOfAStrokeIsReported() async {
        let mac = await SimulatedMac.pointing()
        await mac.show(for: 0.5) { pointingHand.moved($0) }
        #expect(!mac.animator.isBlocked)
        mac.cursor.setBlocked(true)
        await mac.show(for: 0.7) { pointingHand.moved(0.5 + $0) }

        #expect(mac.animator.isBlocked)
    }

    @Test func quickStrokesAndSmallMovesAreNotReported() async {
        let mac = await SimulatedMac.pointing()
        for stroke in 0..<6 {
            let sign = stroke.isMultiple(of: 2) ? 1.0 : -1
            await mac.show(for: 0.2) { pointingHand.moved(sign * (-0.4 + 0.8 * smoothStep($0 / 0.2))) }
            #expect(!mac.animator.isBlocked)
        }
        await mac.show(for: 1) { pointingHand.moved(0.05 * sin(30 * $0)) }

        #expect(!mac.animator.isBlocked)
    }
}
