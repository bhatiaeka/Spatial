import CoreGraphics
import Foundation
import Testing

/// S4: telling a blocked cursor from one that is only reported late.
struct BlockedMovementCheckTests {
    private static let refresh: TimeInterval = 1.0 / 120
    private var check = BlockedMovementCheck(config: PointingConfig())

    /// Moves 20 points with every refresh, as in a very fast stroke.
    @Test mutating func aCursorThatLagsBySixRefreshesIsNotBlocked() {
        for refresh in 0..<240 {
            let time = Double(refresh) * Self.refresh
            check.expectCursor(at: CGPoint(x: 20 * refresh, y: 0), since: time)
            check.check(reportedPosition: CGPoint(x: 20 * max(0, refresh - 6), y: 0), at: time)
            #expect(!check.isBlocked)
        }
    }

    @Test mutating func aCursorThatJustBeganToMoveAfterARestIsNotBlocked() {
        check.begin(at: .zero, time: 0)
        check.expectCursor(at: CGPoint(x: 60, y: 0), since: 5)
        check.check(reportedPosition: .zero, at: 5.01)

        #expect(!check.isBlocked)
    }

    @Test mutating func thirtyPointsAwayAndBackIsNotBlocked() {
        check.begin(at: .zero, time: 0)
        check.expectCursor(at: CGPoint(x: 30, y: 0), since: 1)
        check.expectCursor(at: .zero, since: 1.15)
        for time in [1.05, 1.16, 1.3] {
            check.check(reportedPosition: .zero, at: time)
            #expect(!check.isBlocked)
        }
    }

    @Test mutating func aCursorThatStaysBehindIsBlockedAndThenFree() {
        check.begin(at: .zero, time: 0)
        moveRight(from: 1)
        check.check(reportedPosition: .zero, at: 1.5)
        #expect(check.isBlocked)

        check.check(reportedPosition: CGPoint(x: 80, y: 0), at: 1.6)
        #expect(!check.isBlocked)
    }

    /// At first a blocked cursor is where it should be too, because that is where the finger began.
    @Test mutating func aNewStartAloneDoesNotCountAsMovement() {
        check.begin(at: .zero, time: 0)
        moveRight(from: 1)
        check.check(reportedPosition: .zero, at: 1.5)
        check.begin(at: .zero, time: 3)
        check.expectCursor(at: CGPoint(x: 5, y: 0), since: 3.1)
        check.check(reportedPosition: .zero, at: 3.1)

        #expect(check.isBlocked)
    }

    /// 90 points in half a second.
    private mutating func moveRight(from time: TimeInterval) {
        for refresh in 0..<60 {
            check.expectCursor(at: CGPoint(x: 30 + refresh, y: 0), since: time + Double(refresh) * Self.refresh)
        }
    }

    @Test mutating func isDueTenTimesASecond() {
        #expect(check.isDue(at: 0))
        check.check(reportedPosition: .zero, at: 0)

        #expect(!check.isDue(at: 0.09))
        #expect(check.isDue(at: 0.1))
    }
}
