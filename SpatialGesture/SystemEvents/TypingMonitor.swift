import AppKit

@MainActor
protocol TypingMonitoring {
    var keystrokes: AsyncStream<Date> { get }
    func start()
}

/// Reports key presses in other apps. macOS withholds keystrokes in secure fields such as password boxes.
@MainActor
final class TypingMonitor: TypingMonitoring {
    let keystrokes: AsyncStream<Date>
    private let keystrokesContinuation: AsyncStream<Date>.Continuation
    private var eventMonitor: Any?

    init() {
        (keystrokes, keystrokesContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    /// Call once Accessibility access is granted: a monitor installed earlier never receives key events.
    func start() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [keystrokesContinuation] _ in
            keystrokesContinuation.yield(.now)
        }
    }
}
