import Foundation
import Synchronization
import Testing

/// These run on the real screen refresh, with an injector that only records.
@Suite(.timeLimit(.minutes(1)))
struct ScrollAnimatorTests {
    private let injector = RecordingInjector()
    private let animator: ScrollAnimator

    init() {
        var config = GestureConfig()
        // On a busy Mac a stop can come late, and the page must still be gliding then.
        config.scroll.glideDecaySeconds = 600
        animator = ScrollAnimator(config: config, injector: injector)
    }

    @Test(arguments: [(ScrollAxis.vertical, ScrollAxis.horizontal), (.horizontal, .vertical)])
    func aSlowSwipeArrivesCompletelyAndTheNextOneToo(axis: ScrollAxis, otherAxis: ScrollAxis) async throws {
        for expectedTotal in [Int32(17), 34] {
            animator.follow(PageMovement(axis: axis, pixels: 17))
            while injector.totalPixels(along: axis) < expectedTotal - 1 {
                try await Task.sleep(for: .milliseconds(10))
            }
            try await Task.sleep(for: .milliseconds(50))
            // Rounding can leave the last pixel for the next swipe.
            #expect((expectedTotal - 1...expectedTotal).contains(injector.totalPixels(along: axis)))
        }
        #expect(injector.totalPixels(along: otherAxis) == 0)
    }

    @Test func nothingScrollsAfterStopping() async throws {
        animator.follow(PageMovement(pixels: 2000, glidePixelsPerSecond: 2000))
        while injector.totalPixels(along: .vertical) == 0 {
            try await Task.sleep(for: .milliseconds(5))
        }
        animator.stop()
        let totalWhenStopped = injector.totalPixels(along: .vertical)
        try await Task.sleep(for: .milliseconds(100))

        #expect(injector.totalPixels(along: .vertical) == totalWhenStopped)
    }
}

private final class RecordingInjector: ScrollInjecting {
    private let totals = Mutex<[ScrollAxis: Int32]>([:])

    func totalPixels(along axis: ScrollAxis) -> Int32 {
        totals.withLock { $0[axis, default: 0] }
    }

    func scroll(_ axis: ScrollAxis, byPixels pixels: Int32) {
        totals.withLock { $0[axis, default: 0] += pixels }
    }
}
