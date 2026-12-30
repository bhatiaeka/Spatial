import CoreGraphics
import Testing

struct CursorInjectorTests {
    @Test func theEventCarriesPlaceAndMovement() throws {
        let position = CGPoint(x: 100.25, y: 50.5)
        let event = try #require(CursorInjector.makeEvent(to: position, delta: SIMD2(3, -2), source: nil))

        #expect(event.type == .mouseMoved)
        #expect(event.location == position)
        #expect(event.getIntegerValueField(.mouseEventDeltaX) == 3)
        #expect(event.getIntegerValueField(.mouseEventDeltaY) == -2)
    }
}
