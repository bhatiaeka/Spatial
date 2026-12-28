import Foundation
import simd

/// Fills in positions between camera frames so the HUD can draw at 60 FPS.
///
/// Drawing runs about one camera frame behind: when a frame arrives, the hand glides to it from
/// wherever it is currently drawn, so frames that arrive early or late cause no jump.
struct HandFrameInterpolator {
    private struct Glide {
        let start: HandLandmarks
        let startTime: Date
        let durationSeconds: TimeInterval
    }

    /// A longer gap means tracking was lost in between, so the hand jumps instead of gliding.
    private let maximumGapSeconds: TimeInterval
    private var newest: HandFrame?
    private var glide: Glide?

    init(maximumGapSeconds: TimeInterval) {
        self.maximumGapSeconds = maximumGapSeconds
    }

    mutating func add(_ frame: HandFrame, receivedAt: Date) {
        glide = makeGlide(to: frame, receivedAt: receivedAt)
        newest = frame
    }

    mutating func clear() {
        newest = nil
        glide = nil
    }

    /// Frame-space landmarks to draw at `displayTime`, or `nil` when no hand is visible.
    func frameLandmarks(at displayTime: Date) -> HandLandmarks? {
        guard let newest else { return nil }
        guard let glide else { return newest.frameLandmarks }
        let progress = simd_clamp(displayTime.timeIntervalSince(glide.startTime) / glide.durationSeconds, 0, 1)
        var interpolated = newest.frameLandmarks
        for joint in HandJoint.allCases {
            guard let start = glide.start[joint], let end = newest.frameLandmarks[joint] else { continue }
            interpolated[joint] = simd_mix(start, end, SIMD2(repeating: progress))
        }
        return interpolated
    }

    private func makeGlide(to frame: HandFrame, receivedAt: Date) -> Glide? {
        guard let newest, let drawnNow = frameLandmarks(at: receivedAt) else { return nil }
        let intervalSeconds = frame.capturedAt.timeIntervalSince(newest.capturedAt)
        guard intervalSeconds > 0, intervalSeconds <= maximumGapSeconds else { return nil }
        return Glide(start: drawnNow, startTime: receivedAt, durationSeconds: intervalSeconds)
    }
}
