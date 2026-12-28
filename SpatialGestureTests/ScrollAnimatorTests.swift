import Foundation
import Synchronization
import Testing

/// These run on the real screen refresh, with an injector that only records.
@Suite(.timeLimit(.minutes(1)))
struct ScrollAnimatorTests {
    private let injector = RecordingInjector()
    private let animator: ScrollAnimator

    init() {
        animator = ScrollAnimator(config: GestureConfig(), injector: injector)
    }

    @Test func aSlowSwipeArrivesCompletelyAndTheNextOneToo() async throws {
        for expectedTotal in [Int32(17), 34] {
            animator.follow(PageMovement(pixels: 17))
            while injector.totalPixels < expectedTotal - 1 {
                try await Task.sleep(for: .milliseconds(10))
            }
            try await Task.sleep(for: .milliseconds(50))
            // Rounding can leave the last pixel for the next swipe.
            #expect((expectedTotal - 1...expectedTotal).contains(injector.totalPixels))
        }
    }

    @Test func nothingScrollsAfterStopping() async throws {
        animator.follow(PageMovement(pixels: 2000, glidePixelsPerSecond: 2000))
        while injector.totalPixels == 0 {
            try await Task.sleep(for: .milliseconds(5))
        }
        animator.stop()
        let totalWhenStopped = injector.totalPixels
        try await Task.sleep(for: .milliseconds(100))

        #expect(injector.totalPixels == totalWhenStopped)
        #expect(totalWhenStopped < 2000)
    }
}

private final class RecordingInjector: ScrollInjecting {
    private let total = Mutex<Int32>(0)

    var totalPixels: Int32 { total.withLock { $0 } }

    func scrollVertically(byPixels pixels: Int32) {
        total.withLock { $0 += pixels }
    }
}
