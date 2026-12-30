import Foundation

/// Scrolling and zooming: which of the two moves the page, and by how much. Sends the movement itself.
struct PageGestures: Sendable {
    /// Never both: the one that starts last ends the other.
    var active: ContinuousGesture? {
        if scrollRecognizer.isScrolling { return .scroll }
        return zoomRecognizer.isZooming ? .zoom : nil
    }

    private let config: GestureConfig
    private let pageScroller: any PageScrolling
    private let pageZoomer: any PageZooming
    private var scrollRecognizer: TwoFingerScrollRecognizer
    private var zoomRecognizer: PinchZoomRecognizer

    init(config: GestureConfig, pageScroller: any PageScrolling, pageZoomer: any PageZooming) {
        self.config = config
        self.pageScroller = pageScroller
        self.pageZoomer = pageZoomer
        scrollRecognizer = TwoFingerScrollRecognizer(config: config)
        zoomRecognizer = PinchZoomRecognizer(config: config)
    }

    /// A pose must be held again to scroll or zoom. A glide goes on.
    mutating func reset() {
        scrollRecognizer.reset()
        zoomRecognizer.reset()
    }

    func stopPage() {
        pageScroller.stop()
        pageZoomer.stop()
    }

    func handLossToleranceSeconds(at time: Date) -> TimeInterval {
        if scrollRecognizer.isSwipingSideways(at: time) { return config.scroll.sideways.handLossToleranceSeconds }
        if scrollRecognizer.isScrolling { return config.scroll.handLossToleranceSeconds }
        return zoomRecognizer.isZooming ? config.zoom.exitSeconds : config.handLossToleranceSeconds
    }

    /// Whether the hand is where it may scroll or zoom, or start to.
    func canUse(_ frame: HandFrame, readiness: HandReadiness) -> Bool {
        if scrollRecognizer.isScrolling {
            return readiness.canKeepScrolling(
                with: frame,
                isSwipingSideways: scrollRecognizer.isSwipingSideways(at: frame.capturedAt)
            )
        }
        return zoomRecognizer.isZooming ? readiness.canKeepZooming(with: frame) : readiness.canArm(with: frame)
    }

    mutating func movePage(
        with usableHand: HandFrame?,
        at time: Date,
        readiness: HandReadiness,
        recentPointing: RecentPointing
    ) {
        scrollRecognizer.isPointing = recentPointing.isPointing
        zoomRecognizer.recentPointing = recentPointing
        guard readiness.isPresent else {
            reset()
            return
        }
        // Both poses can linger, so the gesture that starts last ends the other. The fingers never hold a zoom's
        // start between two swipes in recordings.
        let wasScrolling = scrollRecognizer.isScrolling
        let zoomingHand = zoomingHand(from: usableHand, readiness: readiness, isPointing: recentPointing.isPointing)
        let movement = scrollRecognizer.update(
            with: scrollingHand(from: usableHand, readiness: readiness),
            at: time,
            isArmed: readiness.isReady,
            isZooming: zoomRecognizer.isZooming
        )
        if movement.pixels != 0 {
            pageScroller.follow(movement)
        }
        if scrollRecognizer.isScrolling, !wasScrolling {
            zoomRecognizer.reset()
            pageZoomer.stop()
        }
        let zoomMovement = zoomRecognizer.update(with: zoomingHand, at: time, isArmed: readiness.isReady)
        if zoomMovement.logFactor != 0 {
            // A scroll that has ended can still glide. A hand that only closes after a swipe must not cut that short.
            pageScroller.stop()
            pageZoomer.follow(zoomMovement)
        }
        if zoomRecognizer.isZooming, scrollRecognizer.isScrolling {
            scrollRecognizer.reset()
            pageScroller.stop()
        }
    }

    /// A hand that sank while zooming is too low to scroll.
    private func scrollingHand(from usableHand: HandFrame?, readiness: HandReadiness) -> HandFrame? {
        guard let usableHand, scrollRecognizer.isScrolling || readiness.canArm(with: usableHand) else { return nil }
        return usableHand
    }

    /// A hand that sank while pointing or between two swipes to the side is too low to start a zoom.
    private func zoomingHand(from usableHand: HandFrame?, readiness: HandReadiness, isPointing: Bool) -> HandFrame? {
        guard let usableHand else { return nil }
        if isPointing { return readiness.canArm(with: usableHand) ? usableHand : nil }
        guard scrollRecognizer.isScrolling else { return usableHand }
        return readiness.canKeepScrolling(with: usableHand, isSwipingSideways: false) ? usableHand : nil
    }
}
