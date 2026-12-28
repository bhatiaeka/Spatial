import AppKit
import Testing

/// AppKit events are not safe to create on several threads at once.
@MainActor
struct ZoomInjectorTests {
    /// The event fields are undocumented, so this is the first place where a macOS update that changes them shows.
    @Test(arguments: [(ZoomPhase.began, NSEvent.Phase.began, 0), (.changed, .changed, -0.05), (.ended, .ended, 0)])
    func appKitReadsTheEventAsATrackpadZoom(phase: ZoomPhase, expected: NSEvent.Phase, magnification: Double) throws {
        let event = try #require(ZoomInjector.makeEvent(phase, magnification: magnification))
        let received = try #require(NSEvent(cgEvent: event))

        #expect(received.type == .magnify)
        #expect(received.phase == expected)
        #expect(abs(received.magnification - magnification) < 0.0001)
        #expect(received.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty)
    }
}
