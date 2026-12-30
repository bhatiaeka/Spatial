import CoreGraphics
import Foundation

/// Where the cursor is and where it goes, in Quartz points (F8, F11, F13, F14, K3, K4).
struct CursorMotion: Sendable {
    struct Step: Equatable, Sendable {
        let position: CGPoint
        /// Whole points. What is left over is carried to the next step.
        let delta: SIMD2<Int>
    }

    private struct Place {
        let time: TimeInterval
        let position: CGPoint
    }

    private(set) var isFollowing = false
    /// From the step back before a click until the button is up, nothing moves the cursor (K4).
    private(set) var isHeld = false

    private let config: PointingConfig
    private var displayBounds = CGRect.zero
    private var target = CGPoint.zero
    private var current = CGPoint.zero
    private var secondsUntilTarget: TimeInterval = 0
    /// One for each camera picture since following began, with the time at which it was taken.
    private var placesOfPictures: [Place] = []
    private var latestSent: Place?
    private var sentWholePoints = SIMD2<Int>.zero

    init(config: PointingConfig) {
        self.config = config
    }

    /// Where the app itself moved the cursor last, if that is recent enough to know better than macOS.
    func ownPlace(at time: TimeInterval) -> CGPoint? {
        guard let latestSent, time - latestSent.time <= config.ownPlaceSeconds else { return nil }
        return latestSent.position
    }

    /// The cursor stays within `displayBounds` until the next start.
    mutating func begin(at position: CGPoint, within displayBounds: CGRect) {
        self.displayBounds = displayBounds
        current = clamped(position)
        sentWholePoints = Self.wholePoints(current)
        placesOfPictures = []
        isFollowing = true
        rest()
    }

    mutating func follow(_ movement: SIMD2<Double>, pictureTime: TimeInterval) {
        target = clamped(CGPoint(x: target.x + movement.x, y: target.y + movement.y))
        if movement != .zero {
            secondsUntilTarget = config.catchUpSeconds
        }
        placesOfPictures.append(Place(time: pictureTime, position: target))
        placesOfPictures.removeAll { pictureTime - $0.time > config.placeMemorySeconds }
    }

    /// Ends following with one step to the place of this picture. `nil` if the cursor is there already or held, or if
    /// the picture is older than the start.
    mutating func goBack(toPictureTime time: TimeInterval) -> Step? {
        let step = isHeld ? nil : place(atPictureTime: time).flatMap { step(to: $0) }
        stop()
        return step
    }

    /// `nil` if the picture is older than the start, or if following has ended.
    func place(atPictureTime time: TimeInterval) -> CGPoint? {
        guard isFollowing else { return nil }
        return placesOfPictures.last { Self.isPlace($0, notAfter: time) }?.position
    }

    /// Goes back to the place of this picture and stays there until `letGo`. Following goes on from there. Later places
    /// are forgotten, so that F13 and F14 cannot go back to one of them (K3).
    mutating func hold(atPictureTime time: TimeInterval) -> Step? {
        guard let place = place(atPictureTime: time) else { return nil }
        isHeld = true
        placesOfPictures.removeAll { !Self.isPlace($0, notAfter: time) }
        let step = step(to: place)
        rest()
        return step
    }

    mutating func letGo() {
        isHeld = false
    }

    mutating func stop() {
        isFollowing = false
        rest()
    }

    /// Moves in even steps and stops exactly at the target, never past it.
    mutating func advance(bySeconds elapsedSeconds: TimeInterval) -> Step? {
        guard isFollowing, !isHeld, secondsUntilTarget > 0 else { return nil }
        let share = min(1, elapsedSeconds / secondsUntilTarget)
        secondsUntilTarget -= elapsedSeconds
        return step(to: share == 1 ? target : CGPoint(
            x: current.x + (target.x - current.x) * share,
            y: current.y + (target.y - current.y) * share
        ))
    }

    mutating func hasSent(_ position: CGPoint, at time: TimeInterval) {
        latestSent = Place(time: time, position: position)
    }

    private mutating func rest() {
        target = current
        secondsUntilTarget = 0
    }

    private mutating func step(to position: CGPoint) -> Step? {
        guard position != current else { return nil }
        current = position
        let wholePoints = Self.wholePoints(position)
        defer { sentWholePoints = wholePoints }
        return Step(position: position, delta: wholePoints &- sentWholePoints)
    }

    /// The right and lower edge themselves belong to no display, or to the next one.
    private func clamped(_ position: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(position.x, displayBounds.minX), displayBounds.maxX - 1),
            y: min(max(position.y, displayBounds.minY), displayBounds.maxY - 1)
        )
    }

    /// The host time of the same picture can differ by rounding.
    private static func isPlace(_ place: Place, notAfter time: TimeInterval) -> Bool {
        place.time <= time + 1e-6
    }

    private static func wholePoints(_ position: CGPoint) -> SIMD2<Int> {
        SIMD2(Int(position.x.rounded()), Int(position.y.rounded()))
    }
}
