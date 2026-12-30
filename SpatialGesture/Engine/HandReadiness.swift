import CoreGraphics
import Foundation

/// Decides whether the hand has been held up long enough to act, so one that only passes by does nothing.
struct HandReadiness: Sendable {
    private enum Presence {
        case absent
        case dwelling(since: Date)
        case ready(lastSeenAt: Date)
    }

    var isPresent: Bool {
        if case .absent = presence { false } else { true }
    }

    var isReady: Bool {
        if case .ready = presence { true } else { false }
    }

    private let config: GestureConfig
    private var presence: Presence = .absent

    init(config: GestureConfig) {
        self.config = config
    }

    mutating func reset() {
        presence = .absent
    }

    mutating func update(isHandUsable: Bool, at time: Date, lossToleranceSeconds: TimeInterval) {
        switch (presence, isHandUsable) {
        case (.absent, true):
            presence = .dwelling(since: time)
        case (.dwelling(let start), true) where time.timeIntervalSince(start) >= config.activationDwellSeconds:
            presence = .ready(lastSeenAt: time)
        case (.dwelling, false):
            presence = .absent
        case (.ready, true):
            presence = .ready(lastSeenAt: time)
        case (.ready(let lastSeenAt), false) where time.timeIntervalSince(lastSeenAt) > lossToleranceSeconds:
            presence = .absent
        case (.absent, false), (.dwelling, true), (.ready, false):
            break
        }
    }

    func canArm(with frame: HandFrame) -> Bool {
        isUpright(frame, in: config.activeZone)
    }

    /// The hand often sinks while zooming.
    func canKeepZooming(with frame: HandFrame) -> Bool {
        isUpright(frame, in: config.zoom.activeZone)
    }

    /// A pointing hand may sink as low as while zooming, be tilted, and hide its palm.
    func canKeepPointing(with frame: HandFrame) -> Bool {
        guard frame.frameLandmarks.isIndexFingerVisible else { return false }
        guard let palm = frame.frameLandmarks[.middleMCP] else { return true }
        return palm.y >= config.pointing.lowestPalmHeight
    }

    /// Less strict than arming: fingers tipped forward make the hand look small and often hide the palm.
    /// The palm often sinks to the bottom of the frame when one swipe to the side follows another.
    func canKeepScrolling(with frame: HandFrame, isSwipingSideways: Bool) -> Bool {
        guard frame.frameLandmarks.isIndexFingerVisible else { return false }
        guard let palm = frame.frameLandmarks[.middleMCP] else { return true }
        let zone = isSwipingSideways ? config.scroll.sideways.activeZone : config.activeZone
        return isPalm(palm, in: zone, aspectRatio: frame.aspectRatio)
    }

    private func isUpright(_ frame: HandFrame, in zone: CGRect) -> Bool {
        guard let handSpace = frame.handSpace, let palm = frame.frameLandmarks[.middleMCP] else { return false }
        return handSpace.wristToMiddleMCPDistance >= config.minActivationHandScale
            && isPalm(palm, in: zone, aspectRatio: frame.aspectRatio)
    }

    /// The zone is a fraction of the frame, so this undoes the aspect correction on x.
    private func isPalm(_ palm: SIMD2<Double>, in zone: CGRect, aspectRatio: Double) -> Bool {
        zone.contains(CGPoint(x: palm.x / aspectRatio, y: palm.y))
    }
}
