import CoreGraphics
import Foundation
import Testing

/// How macOS events are read. Nothing here listens to the real trackpad.
struct RealPointerMonitorTests {
    private let ownProcess = getpid()

    private func reading(_ type: CGEventType, _ event: CGEvent) -> RealPointerMonitor.Reading? {
        RealPointerMonitor.reading(type, event, ownProcess: ownProcess)
    }

    private func makeEvent(_ type: CGEventType, process: pid_t = 0) throws -> CGEvent {
        let event = try #require(CGEvent(
            mouseEventSource: nil,
            mouseType: type,
            mouseCursorPosition: .zero,
            mouseButton: .left
        ))
        event.setIntegerValueField(.eventSourceUnixProcessID, value: Int64(process))
        return event
    }

    @Test func ignoresTheAppsOwnMovement() throws {
        for (process, expected) in [(0, RealPointerMonitor.Reading.input(.moved(points: 5))), (ownProcess, nil)] {
            let event = try makeEvent(.mouseMoved, process: process)
            event.setIntegerValueField(.mouseEventDeltaX, value: 3)
            event.setIntegerValueField(.mouseEventDeltaY, value: -4)

            #expect(reading(.mouseMoved, event) == expected)
        }
    }

    @Test func knowsPressesAndDrags() throws {
        let event = try makeEvent(.leftMouseDown)

        #expect(reading(.leftMouseDown, event) == .input(.pressed(button: 0)))
        #expect(reading(.rightMouseUp, event) == .input(.released(button: 1)))
        #expect(reading(.leftMouseDragged, event) == .input(.moved(points: 0)))
    }

    @Test func scrollingThatGlidesOnDoesNotCount() throws {
        let event = try #require(CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 1,
            wheel1: 5,
            wheel2: 0,
            wheel3: 0
        ))
        event.setIntegerValueField(.eventSourceUnixProcessID, value: 0)
        #expect(reading(.scrollWheel, event) == .input(.scrolled))

        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 2)
        #expect(reading(.scrollWheel, event) == nil)
    }

    @Test func bothWaysOfTurningTheViewOffAreKnown() throws {
        let event = try makeEvent(.mouseMoved)

        #expect(reading(.tapDisabledByTimeout, event) == .turnedOffForBeingSlow)
        #expect(reading(.tapDisabledByUserInput, event) == .turnedOffOnRequest)
    }

    @Test func nothingIsFreeBeforeTheFirstStart() {
        let monitor = RealPointerMonitor(config: PointingConfig())

        #expect(monitor.state(atHostTime: 5) == .unavailable(.notWatching))
    }
}
