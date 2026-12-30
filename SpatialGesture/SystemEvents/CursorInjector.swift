import CoreGraphics

/// The cursor as macOS sees it. In Quartz points.
protocol CursorInjecting: Sendable {
    /// Can lag behind an event that was just sent. `nil` if macOS does not say.
    var reportedPosition: CGPoint? { get }
    /// `nil` if the position is on no display.
    func displayBounds(at position: CGPoint) -> CGRect?
    func moveCursor(to position: CGPoint, delta: SIMD2<Int>)
}

/// Sends "mouse moved" events, so buttons, the Dock and hot corners react as with the trackpad. macOS drops them without
/// Accessibility access.
struct CursorInjector: CursorInjecting, @unchecked Sendable {
    /// Not marked as `Sendable`, but never changed here.
    private let source = Self.makeSource()

    /// For everything the app sends in place of the trackpad.
    static func makeSource() -> CGEventSource? {
        let source = CGEventSource(stateID: .combinedSessionState)
        // By default macOS ignores the trackpad for 0.25 s after such an event.
        source?.localEventsSuppressionInterval = 0
        let permitEverything: CGEventFilterMask = [
            .permitLocalMouseEvents, .permitLocalKeyboardEvents, .permitSystemDefinedEvents
        ]
        let suppressionStates: [CGEventSuppressionState] = [
            .eventSuppressionStateSuppressionInterval, .eventSuppressionStateRemoteMouseDrag
        ]
        for state in suppressionStates {
            source?.setLocalEventsFilterDuringSuppressionState(permitEverything, state: state)
        }
        return source
    }

    var reportedPosition: CGPoint? { CGEvent(source: nil)?.location }

    func displayBounds(at position: CGPoint) -> CGRect? {
        var display = CGDirectDisplayID()
        var displayCount: UInt32 = 0
        guard CGGetDisplaysWithPoint(position, 1, &display, &displayCount) == .success,
              displayCount > 0 else { return nil }
        return CGDisplayBounds(display)
    }

    func moveCursor(to position: CGPoint, delta: SIMD2<Int>) {
        Self.makeEvent(to: position, delta: delta, source: source)?.post(tap: .cgSessionEventTap)
    }

    static func makeEvent(to position: CGPoint, delta: SIMD2<Int>, source: CGEventSource?) -> CGEvent? {
        let event = CGEvent(
            mouseEventSource: source,
            mouseType: .mouseMoved,
            mouseCursorPosition: position,
            mouseButton: .left
        )
        event?.setIntegerValueField(.mouseEventDeltaX, value: Int64(delta.x))
        event?.setIntegerValueField(.mouseEventDeltaY, value: Int64(delta.y))
        return event
    }
}
