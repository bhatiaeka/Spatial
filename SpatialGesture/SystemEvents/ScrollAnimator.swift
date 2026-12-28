import AppKit
import Synchronization

struct PageMovement: Equatable, Sendable {
    /// Positive moves the page up, revealing what is below.
    var pixels = 0.0
    /// How fast the page glides on in the same direction, never negative.
    var glidePixelsPerSecond = 0.0
}

protocol PageScrolling: Sendable {
    /// Positive moves the page up, revealing what is below.
    func follow(_ movement: PageMovement)
    /// Stops at once, including a glide.
    func stop()
}

/// Moves the page on every screen refresh while a scroll or its glide lasts.
final class ScrollAnimator: PageScrolling {
    private let motion: Mutex<ScrollMotion>
    private let injector: any ScrollInjecting
    @MainActor private lazy var refreshes = ScreenRefreshes { [weak self] elapsedSeconds in
        self?.scroll(afterSeconds: elapsedSeconds) ?? false
    }

    init(config: GestureConfig, injector: any ScrollInjecting) {
        motion = Mutex(ScrollMotion(config: config))
        self.injector = injector
    }

    func follow(_ movement: PageMovement) {
        motion.withLock { $0.follow(movement) }
        Task { @MainActor in refreshes.start() }
    }

    func stop() {
        motion.withLock { $0.stop() }
    }

    /// Returns whether the page is still moving.
    private func scroll(afterSeconds elapsedSeconds: TimeInterval) -> Bool {
        // Sending under the lock means nothing can scroll once `stop()` has returned.
        motion.withLock { motion in
            let pixels = motion.advance(bySeconds: elapsedSeconds)
            if pixels != 0 {
                injector.scrollVertically(byPixels: pixels)
            }
            return !motion.isAtRest
        }
    }
}

/// Calls back on each refresh of the screen under the pointer, until told to stop.
@MainActor
private final class ScreenRefreshes: NSObject {
    private let onRefresh: @MainActor (TimeInterval) -> Bool
    private var displayLink: CADisplayLink?
    private var lastTimestamp: TimeInterval?

    init(onRefresh: @escaping @MainActor (TimeInterval) -> Bool) {
        self.onRefresh = onRefresh
    }

    /// Does nothing while already running.
    func start() {
        guard displayLink == nil else { return }
        let screenUnderPointer = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        displayLink = (screenUnderPointer ?? NSScreen.main)?.displayLink(target: self, selector: #selector(refresh))
        // The common modes keep it running while a menu is open.
        displayLink?.add(to: .main, forMode: .common)
    }

    @objc private func refresh(_ displayLink: CADisplayLink) {
        let elapsedSeconds = lastTimestamp.map { displayLink.timestamp - $0 } ?? displayLink.duration
        lastTimestamp = displayLink.timestamp
        guard !onRefresh(elapsedSeconds) else { return }
        displayLink.invalidate()
        self.displayLink = nil
        lastTimestamp = nil
    }
}
