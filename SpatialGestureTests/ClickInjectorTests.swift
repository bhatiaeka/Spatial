import CoreGraphics
import Foundation
import Synchronization
import Testing

/// Remembers the events instead of sending them.
private final class SentClicks: Sendable {
    struct Event {
        let type: CGEventType
        let place: CGPoint
        let clickCount: Int64
        let time: TimeInterval
    }

    private let recordedEvents = Mutex<[Event]>([])

    var events: [Event] { recordedEvents.withLock { $0 } }
    var types: [CGEventType] { events.map(\.type) }

    func add(_ event: CGEvent) {
        let sent = Event(
            type: event.type,
            place: event.location,
            clickCount: event.getIntegerValueField(.mouseEventClickState),
            time: HostClock.now
        )
        recordedEvents.withLock { $0.append(sent) }
    }
}

/// What is sent (K4).
struct ClickInjectorTests {
    @Test func onePressAndOneReleaseAreSentAlsoAfterCancelling() async throws {
        let sent = SentClicks()
        let place = CGPoint(x: 300.5, y: 200)
        let injector = ClickInjector { sent.add($0) }
        let task = Task { try await injector.click(at: place) }
        task.cancel()
        try await task.value

        let events = sent.events
        try #require(sent.types == [.leftMouseDown, .leftMouseUp])
        #expect(events.allSatisfy { distance($0.place, place) < 1 && $0.clickCount == 1 })
        #expect((0.019...0.5).contains(events[1].time - events[0].time))
    }

    /// A thread of its own is quick enough to quit while the button is down.
    @Test func quittingWaitsForTheReleaseAndPreventsFurtherClicks() async {
        let sent = SentClicks()
        let isPressed = DispatchSemaphore(value: 0)
        let injector = ClickInjector { event in
            sent.add(event)
            isPressed.signal()
        }
        let typesAfterClosing = await withCheckedContinuation { continuation in
            Thread.detachNewThread {
                _ = Task { try await injector.click(at: .zero) }
                isPressed.wait()
                injector.close()
                continuation.resume(returning: sent.types)
            }
        }
        #expect(typesAfterClosing == [.leftMouseDown, .leftMouseUp])

        await #expect(throws: ClickError.closed) { try await injector.click(at: .zero) }
        #expect(sent.events.count == 2)
    }
}
