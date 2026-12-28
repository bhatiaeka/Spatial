import AppKit

/// Calls back on each refresh of the screen under the pointer, until told to stop.
@MainActor
final class ScreenRefreshes: NSObject {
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
