import CoreGraphics

protocol ScrollInjecting: Sendable {
    /// Positive moves the page up, revealing what is below.
    func scrollVertically(byPixels pixels: Int32)
}

/// Sends scroll events to the window under the pointer. macOS drops them without Accessibility access.
struct ScrollInjector: ScrollInjecting {
    func scrollVertically(byPixels pixels: Int32) {
        Self.makeEvent(movingPageUpByPixels: pixels)?.post(tap: .cgSessionEventTap)
    }

    static func makeEvent(movingPageUpByPixels pixels: Int32) -> CGEvent? {
        let event = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 1,
            // Quartz counts moving the page down as positive.
            wheel1: -pixels,
            wheel2: 0,
            wheel3: 0
        )
        // A held Command or Control key would otherwise turn the scroll into a zoom.
        event?.flags = []
        return event
    }
}
