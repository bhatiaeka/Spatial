import Foundation
import Testing

/// Speeds are in hand lengths per second.
struct SidewaysDirectionEstimateTests {
    private var estimate = SidewaysDirectionEstimate(config: SidewaysSwipeConfig())
    private var latestStart = testStart

    @Test mutating func aWayBackThatSetsOffAsFastAsTheSwipesDoesNotCount() {
        swipeRight(times: 3)
        learn(.left, setOffSpeed: 20)

        #expect(!estimate.allowsSwipe(.left, isRightAfterOppositeSwipe: true))
    }

    /// However many swipes came before.
    @Test(arguments: [1, 10])
    mutating func oneClearSwipeTheOtherWayChangesTheDirection(earlierSwipes: Int) {
        swipeRight(times: earlierSwipes)
        learn(.left, setOffSpeed: 36)

        #expect(estimate.allowsSwipe(.left, isRightAfterOppositeSwipe: true))
        #expect(!estimate.allowsSwipe(.right, isRightAfterOppositeSwipe: true))
    }

    @Test mutating func inDoubtAMoveCountsUnlessItFollowsAnOppositeSwipe() {
        learn(.right, setOffSpeed: 7.5)

        #expect(estimate.allowsSwipe(.right, isRightAfterOppositeSwipe: false))
        #expect(!estimate.allowsSwipe(.right, isRightAfterOppositeSwipe: true))
    }

    @Test mutating func aFirstMoveThatSetsOffSlowlyDoesNotCount() {
        learn(.right, setOffSpeed: 6)

        #expect(!estimate.allowsSwipe(.right, isRightAfterOppositeSwipe: false))
    }

    @Test(arguments: [(0.4, false), (0.6, true)])
    mutating func afterARestTheNextSwipeMayGoEitherWay(restSeconds: TimeInterval, counts: Bool) {
        swipeRight(times: 3)
        learn(.left, setOffSpeed: 10, afterSeconds: restSeconds)

        #expect(estimate.allowsSwipe(.left, isRightAfterOppositeSwipe: true) == counts)
    }

    @Test mutating func earlierMovesOfAHandThatTurnsOutLargerCountAsSlower() {
        learn(.right, setOffSpeed: 10)
        estimate.scale(by: 0.5)
        learn(.left, setOffSpeed: 7)

        #expect(estimate.allowsSwipe(.left, isRightAfterOppositeSwipe: true))
    }

    private mutating func swipeRight(times: Int) {
        for _ in 0..<times {
            learn(.right, setOffSpeed: 20)
            learn(.left, setOffSpeed: 5)
        }
        learn(.right, setOffSpeed: 20)
    }

    private mutating func learn(
        _ direction: SidewaysDirection,
        setOffSpeed: Double,
        afterSeconds restSeconds: TimeInterval = 0.1
    ) {
        latestStart += restSeconds
        estimate.learn(from: direction, setOffSpeed: setOffSpeed, startedAt: latestStart)
        estimate.noteMovement(at: latestStart)
    }
}
