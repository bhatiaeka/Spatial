import CoreGraphics

protocol ScrollInjecting: Sendable {
    /// Positive reveals what is further down or further to the right.
    func scroll(_ axis: ScrollAxis, byPixels pixels: Int32)
}

/// Sends scroll events to the window under the pointer. macOS drops them without Accessibility access.
struct ScrollInjector: ScrollInjecting {
    func scroll(_ axis: ScrollAxis, byPixels pixels: Int32) {
        Self.makeEvent(axis, scrollingByPixels: pixels)?.post(tap: .cgSessionEventTap)
    }

    /// The event has no scroll phases. With them, browsers take a sideways scroll at the edge of a page for a swipe
    /// that goes back or forward.
    static func makeEvent(_ axis: ScrollAxis, scrollingByPixels pixels: Int32) -> CGEvent? {
        let event = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            // Quartz counts the other way: positive reveals what is further up or further to the left.
            wheel1: axis == .vertical ? -pixels : 0,
            wheel2: axis == .horizontal ? -pixels : 0,
            wheel3: 0
        )
        // A held Command or Control key would otherwise turn the scroll into a zoom.
        event?.flags = []
        return event
    }
}
