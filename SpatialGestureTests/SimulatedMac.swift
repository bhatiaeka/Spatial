import CoreGraphics
import Foundation
import Synchronization

/// The app without camera, screen and trackpad: simulated pictures go through the real engine and cursor animator.
final class SimulatedMac {
    enum Event: Equatable {
        case started
        case ended(PointingEnd)
    }

    /// From the picture until the app knows it.
    static let cameraDelay: TimeInterval = 0.1
    /// As in recordings. Three pictures take a little longer than 0.1 s.
    static let secondsPerPicture: TimeInterval = 0.0335
    private static let refreshesPerPicture = 4

    let cursor: SimulatedCursor
    let trackpad: SimulatedTrackpad
    let scrolls = ScrollRecorder()
    let zooms = ZoomRecorder()
    let windows = SimulatedWindows()
    let clicks = SimulatedClicks()
    let animator: CursorAnimator
    let engine: GestureEngine
    let clicker: TapClicker
    /// The app's.
    let clock: SimulatedClock
    var noise = 0.0
    /// When the next picture is taken.
    private(set) var time: TimeInterval = 100
    /// With the time of the picture.
    private(set) var timedEvents: [(event: Event, time: TimeInterval)] = []

    private let wayBack: WayBackRecorder
    private var builder = HandFrameBuilder(
        filterParameters: GestureConfig().smoothing,
        maximumGapSeconds: GestureConfig().maxReadingGapSeconds
    )
    private var random: SeededRandom
    private var hasStarted = false

    init(
        cursor: SimulatedCursor = SimulatedCursor(),
        trackpad: SimulatedTrackpad = SimulatedTrackpad(),
        seed: UInt64 = 1
    ) {
        self.cursor = cursor
        self.trackpad = trackpad
        random = SeededRandom(seed: seed)
        let clock = SimulatedClock(100)
        self.clock = clock
        animator = CursorAnimator(
            config: PointingConfig(),
            injector: cursor,
            realPointer: trackpad,
            now: { clock.time },
            followsScreenRefreshes: false
        )
        wayBack = WayBackRecorder(cursor: animator)
        engine = GestureEngine(config: GestureConfig(), pageScroller: scrolls, pageZoomer: zooms, cursor: wayBack)
        clicker = TapClicker(
            config: KnuckleTapConfig(),
            cursor: animator,
            windows: windows,
            clicks: clicks,
            now: { clock.time }
        )
    }

    /// Holds the pose until pointing has begun.
    static func pointing(
        _ hand: SimulatedHand = pointingHand,
        cursor: SimulatedCursor = SimulatedCursor(),
        trackpad: SimulatedTrackpad = SimulatedTrackpad()
    ) async -> SimulatedMac {
        let mac = SimulatedMac(cursor: cursor, trackpad: trackpad)
        await mac.show(hand, for: 0.6)
        return mac
    }

    var events: [Event] { timedEvents.map(\.event) }
    var isPointing: Bool { events.last == .started }
    var startCount: Int { events.count { $0 == .started } }
    var latestEventTime: TimeInterval? { timedEvents.last?.time }
    var lastEnd: PointingEnd? {
        if case .ended(let end) = events.last { end } else { nil }
    }
    var wasLowered: Bool {
        if case .lowered = lastEnd { true } else { false }
    }
    /// The picture whose place the cursor went back to last.
    var wentBackTo: TimeInterval? { wayBack.latest }
    /// What the app's clock says.
    var now: TimeInterval { clock.time }

    /// One picture, and the screen refreshes until the next one.
    func show(_ hand: SimulatedHand?) async {
        if !hasStarted {
            hasStarted = true
            await engine.handle(.trackingEnabled(at: Self.date(time)))
        }
        clock.time = time + Self.cameraDelay
        await handle(.picture(picture(of: hand)))
        for _ in 0..<Self.refreshesPerPicture {
            _ = animator.advance(bySeconds: Self.secondsPerPicture / Double(Self.refreshesPerPicture))
            // A little less, so that the last refresh comes before the next picture.
            clock.time += Self.secondsPerPicture / Double(Self.refreshesPerPicture) - 1e-9
        }
        time += Self.secondsPerPicture
    }

    /// `hand` gets the seconds since the start of this part.
    func show(for seconds: TimeInterval, _ hand: (TimeInterval) -> SimulatedHand?) async {
        for picture in 0..<Int((seconds / Self.secondsPerPicture).rounded()) {
            await show(hand(Double(picture) * Self.secondsPerPicture))
        }
    }

    func show(_ hand: SimulatedHand?, for seconds: TimeInterval) async {
        await show(for: seconds) { _ in hand }
    }

    /// A quick tap of the thumb. `change` gets how much of it is over, from 0 to 1, for what else the hand does.
    func tapKnuckle(
        with hand: SimulatedHand = pointingHand,
        _ change: (Double, inout SimulatedHand) -> Void = { _, _ in }
    ) async {
        await show(for: 0.27) { time in
            hand.with {
                $0.thumb *= 1 - 0.8 * sin(.pi * time / 0.27)
                change(time / 0.27, &$0)
            }
        }
    }

    func pauseCamera(for seconds: TimeInterval) {
        time += seconds
    }

    func pressKey() async {
        await handle(.keystroke(at: Self.date(now)))
    }

    func handle(_ event: EngineEvent) async {
        let wasPointing = await engine.pointing.isPointing
        if case .picture(let picture) = event {
            let activeGesture = await engine.handle(picture)
            await clicker.watch(picture, activeGesture: activeGesture)
        } else {
            await engine.handle(event)
        }
        let isPointing = await engine.pointing.isPointing
        guard wasPointing != isPointing else { return }
        if isPointing {
            timedEvents.append((.started, time))
        } else if let end = await engine.pointing.latestEnd {
            timedEvents.append((.ended(end.reason), end.time))
        }
    }

    /// The next picture, without showing it to the app.
    func picture(of hand: SimulatedHand?) -> CameraPicture {
        let detected = hand.map { $0.detected(noise: noise, random: &random) }
        let date = Self.date(time)
        let frame = detected.flatMap { builder.makeFrame(from: $0, aspectRatio: testAspectRatio, capturedAt: date) }
        return CameraPicture(
            reading: frame.map(HandReading.hand) ?? .noHand(at: date),
            hostTime: time,
            unsmoothed: detected.map {
                LandmarkNormalizer.frameSpace(fromVision: $0.visionLandmarks, aspectRatio: testAspectRatio)
            }
        )
    }

    private static func date(_ time: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: time)
    }
}

/// Passes everything on, and remembers how far back the cursor was sent.
private final class WayBackRecorder: CursorMoving {
    private let cursor: any CursorMoving
    private let latestTime = Mutex<TimeInterval?>(nil)

    init(cursor: any CursorMoving) {
        self.cursor = cursor
    }

    var latest: TimeInterval? { latestTime.withLock { $0 } }
    var isBlocked: Bool { cursor.isBlocked }

    func begin() -> Bool { cursor.begin() }
    func follow(_ movement: SIMD2<Double>, hostTime: TimeInterval) -> Bool { cursor.follow(movement, hostTime: hostTime) }
    func stop() { cursor.stop() }

    func goBack(toHostTime time: TimeInterval) {
        latestTime.withLock { $0 = time }
        cursor.goBack(toHostTime: time)
    }
}
