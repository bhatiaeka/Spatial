import Foundation
import Testing

/// T2 and T3: how long the real trackpad or mouse keeps the cursor.
struct PointerUseTests {
    private var use = PointerUse(config: PointingConfig())

    private func isFree(at time: TimeInterval) -> Bool {
        if case .free = use.state(at: time) { true } else { false }
    }

    @Test mutating func waitsOneSecondAfterMovement() {
        #expect(isFree(at: 0))
        use.add(.moved(points: 3), at: 1)

        #expect(!isFree(at: 1.9))
        #expect(isFree(at: 2.01))
    }

    @Test mutating func waitsOneSecondAfterScrolling() {
        use.add(.scrolled, at: 1)

        #expect(!isFree(at: 1.9))
        #expect(isFree(at: 2.01))
    }

    @Test mutating func waitsOnlyForTheReleaseIfAPressHardlyMovedTheCursor() {
        use.add(.moved(points: 1.5), at: 0.9)
        use.add(.pressed(button: 0), at: 1)
        #expect(use.state(at: 1.05) == .inUse)
        use.add(.moved(points: 1), at: 1.05)
        use.add(.released(button: 0), at: 1.1)

        #expect(isFree(at: 1.11))
    }

    @Test(arguments: [5.0, 4.0])
    mutating func waitsAfterMovementJustBeforeAPress(_ points: Double) {
        use.add(.moved(points: points), at: 0.9)
        use.add(.pressed(button: 0), at: 1)
        use.add(.released(button: 0), at: 1.1)

        #expect(!isFree(at: 1.2))
        #expect(isFree(at: 2.2))
    }

    @Test mutating func waitsAfterADrag() {
        use.add(.pressed(button: 0), at: 1)
        use.add(.moved(points: 4.5), at: 1.05)
        use.add(.released(button: 0), at: 1.1)

        #expect(!isFree(at: 1.2))
        #expect(isFree(at: 2.2))
    }

    @Test mutating func waitsAfterScrollingWithAButtonDown() {
        use.add(.pressed(button: 0), at: 1)
        use.add(.scrolled, at: 1.05)
        use.add(.released(button: 0), at: 1.1)

        #expect(!isFree(at: 1.9))
        #expect(isFree(at: 2.2))
    }

    @Test mutating func movementLongBeforeAPressStillCountsOnItsOwn() {
        use.add(.moved(points: 30), at: 0.6)
        use.add(.pressed(button: 0), at: 1)
        use.add(.released(button: 0), at: 1.1)

        #expect(!isFree(at: 1.5))
        #expect(isFree(at: 1.65))
    }

    @Test mutating func aHeldButtonIsNeverFree() {
        use.add(.pressed(button: 0), at: 1)
        use.add(.pressed(button: 1), at: 1.2)
        use.add(.released(button: 0), at: 1.3)
        #expect(!isFree(at: 60))
        use.add(.released(button: 1), at: 60)

        #expect(isFree(at: 60.01))
    }

    @Test mutating func everyUseIsCountedAlsoAShortPress() {
        let before = use.state(at: 1)
        use.add(.pressed(button: 0), at: 1)
        use.add(.released(button: 0), at: 1.05)

        #expect(isFree(at: 1.06))
        #expect(use.state(at: 1.06) != before)
    }

    @Test mutating func aViewThatWasTurnedOffForAMomentCountsAsUse() {
        use.add(.missed(buttonsDown: []), at: 1)
        #expect(!isFree(at: 1.9))
        #expect(isFree(at: 2.01))

        use.add(.missed(buttonsDown: [0]), at: 3)
        #expect(!isFree(at: 60))
    }

    @Test func withoutAViewOfTheTrackpadNothingIsFree() {
        let blind = PointerUse(config: PointingConfig(), error: .turnedOffBySystem)

        #expect(blind.state(at: 5) == .unavailable(.turnedOffBySystem))
    }
}
