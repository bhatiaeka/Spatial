@preconcurrency import CoreFoundation
import CoreGraphics
import Foundation
import Synchronization

/// Watches the real trackpad and mouse. The one place that knows whether the app may move the cursor.
protocol RealPointerMonitoring: Sendable {
    /// Call once Accessibility access is granted. Never shows a prompt. If it fails, `state(atHostTime:)` says why.
    func start()
    func stop()
    func state(atHostTime: TimeInterval) -> RealPointerState
}

/// Listens to macOS events without ever changing or holding back one. The events arrive on a thread of their own, so the
/// trackpad is noticed even while the app is busy.
final class RealPointerMonitor: RealPointerMonitoring {
    enum Reading: Equatable {
        case input(PointerUse.Input)
        case turnedOffForBeingSlow
        case turnedOffOnRequest
    }

    private struct Tap {
        let port: CFMachPort
        let runLoop: CFRunLoop
    }

    private static let watchedEvents: [CGEventType] = [
        .mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
        .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .scrollWheel
    ]

    private let config: PointingConfig
    private let use: Mutex<PointerUse>
    private let tap = Mutex<Tap?>(nil)

    init(config: PointingConfig) {
        self.config = config
        use = Mutex(PointerUse(config: config, error: .notWatching))
    }

    func state(atHostTime time: TimeInterval) -> RealPointerState {
        use.withLock { $0.state(at: time) }
    }

    func start() {
        stop()
        // Without access, creating the tap would make macOS ask for it.
        guard CGPreflightListenEventAccess(), let port = makePort() else {
            use.withLock { $0.error = .notPermitted }
            return
        }
        use.withLock { use in
            use = PointerUse(config: config)
            // Nobody saw what happened until now. A button may be down already.
            use.add(.missed(buttonsDown: Self.buttonsDown()), at: HostClock.now)
        }
        let isListening = DispatchSemaphore(value: 0)
        let thread = Thread { [self] in
            let runLoop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(runLoop, CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
            tap.withLock { $0 = runLoop.map { Tap(port: port, runLoop: $0) } }
            isListening.signal()
            CFRunLoopRun()
        }
        thread.name = "com.spatialgesture.real-pointer"
        thread.qualityOfService = .userInteractive
        thread.start()
        isListening.wait()
    }

    func stop() {
        use.withLock { $0.error = .notWatching }
        tap.withLock { tap in
            guard let current = tap else { return }
            CFMachPortInvalidate(current.port)
            CFRunLoopStop(current.runLoop)
            tap = nil
        }
    }

    /// `nil` for the app's own events, and for scrolling that glides on after the fingers have left the trackpad.
    static func reading(_ type: CGEventType, _ event: CGEvent, ownProcess: pid_t) -> Reading? {
        if type == .tapDisabledByTimeout { return .turnedOffForBeingSlow }
        if type == .tapDisabledByUserInput { return .turnedOffOnRequest }
        guard event.getIntegerValueField(.eventSourceUnixProcessID) != Int64(ownProcess) else { return nil }
        switch type {
        case .leftMouseDown: return .input(.pressed(button: 0))
        case .leftMouseUp: return .input(.released(button: 0))
        case .rightMouseDown: return .input(.pressed(button: 1))
        case .rightMouseUp: return .input(.released(button: 1))
        case .otherMouseDown: return .input(.pressed(button: buttonNumber(of: event)))
        case .otherMouseUp: return .input(.released(button: buttonNumber(of: event)))
        case .scrollWheel:
            return event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0 ? .input(.scrolled) : nil
        default:
            let points = hypot(
                event.getDoubleValueField(.mouseEventDeltaX),
                event.getDoubleValueField(.mouseEventDeltaY)
            )
            return .input(.moved(points: points))
        }
    }

    private func makePort() -> CFMachPort? {
        CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: Self.watchedEvents.reduce(0) { $0 | CGEventMask(1) << CGEventMask($1.rawValue) },
            callback: { _, type, event, monitor in
                if let monitor {
                    Unmanaged<RealPointerMonitor>.fromOpaque(monitor).takeUnretainedValue().handle(type, event)
                }
                return Unmanaged.passUnretained(event)
            },
            // The tap's thread keeps the monitor alive.
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) {
        let time = HostClock.now
        switch Self.reading(type, event, ownProcess: getpid()) {
        case .input(let input):
            use.withLock { $0.add(input, at: time) }
        case .turnedOffForBeingSlow:
            // Nobody knows what happened until now, so it counts as a use.
            use.withLock { $0.add(.missed(buttonsDown: Self.buttonsDown()), at: time) }
            tap.withLock { tap in
                guard let tap else { return }
                CGEvent.tapEnable(tap: tap.port, enable: true)
            }
        case .turnedOffOnRequest:
            use.withLock { $0.error = .turnedOffBySystem }
        case nil:
            break
        }
    }

    private static func buttonNumber(of event: CGEvent) -> Int {
        Int(event.getIntegerValueField(.mouseEventButtonNumber))
    }

    /// Only of the real trackpad and mouse. The app's own press must never look like a button that is held (K6).
    private static func buttonsDown() -> Set<Int> {
        let buttons: [CGMouseButton] = [.left, .right, .center]
        return Set(buttons.filter { CGEventSource.buttonState(.hidSystemState, button: $0) }.map { Int($0.rawValue) })
    }
}
