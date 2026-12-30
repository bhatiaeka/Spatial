import CoreGraphics
import Foundation
import Synchronization

protocol Clicking: Sendable {
    /// Presses and releases the left button once. In Quartz points: origin at the top left of the main display. Returns
    /// after the release, which cancelling does not skip.
    func click(at position: CGPoint) async throws(ClickError)
}

enum ClickError: Error {
    /// Then nothing was sent, not even the press.
    case eventNotMade
    case closed
}

/// Sends a real press and release (K4). macOS drops them without Accessibility access.
final class ClickInjector: Clicking, @unchecked Sendable {
    private static let secondsDown: TimeInterval = 0.02

    /// Not marked as `Sendable`, but only used on `queue`.
    private let source = CursorInjector.makeSource()
    private let send: @Sendable (CGEvent) -> Void
    /// Of its own, so that the release never waits behind other work while the button is down.
    private let queue = DispatchQueue(label: "com.spatialgesture.clicks", qos: .userInteractive)
    /// Locked from the press until the release.
    private let isClosed = Mutex(false)

    init(send: @escaping @Sendable (CGEvent) -> Void = { $0.post(tap: .cgSessionEventTap) }) {
        self.send = send
    }

    func click(at position: CGPoint) async throws(ClickError) {
        let result: Result<Void, ClickError> = await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.pressAndRelease(at: position))
            }
        }
        try result.get()
    }

    /// For quitting. Waits for the release if the button is down, and nothing is pressed after this.
    func close() {
        isClosed.withLock { $0 = true }
    }

    private func pressAndRelease(at position: CGPoint) -> Result<Void, ClickError> {
        isClosed.withLock { isClosed in
            guard !isClosed else { return .failure(.closed) }
            // Both are made first: a press without a release would be a drag that never ends.
            guard let press = Self.makeEvent(.leftMouseDown, at: position, source: source),
                  let release = Self.makeEvent(.leftMouseUp, at: position, source: source) else {
                return .failure(.eventNotMade)
            }
            send(press)
            Thread.sleep(forTimeInterval: Self.secondsDown)
            send(release)
            return .success(())
        }
    }

    private static func makeEvent(_ type: CGEventType, at position: CGPoint, source: CGEventSource?) -> CGEvent? {
        let event = CGEvent(
            mouseEventSource: source,
            mouseType: type,
            mouseCursorPosition: position,
            mouseButton: .left
        )
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        return event
    }
}
