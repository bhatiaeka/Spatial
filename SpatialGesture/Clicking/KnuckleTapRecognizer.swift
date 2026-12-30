import Foundation
import simd

/// Recognizes a tap of the thumb on the index knuckle (K1, K2), and knows which picture the click belongs to (K3). It
/// only watches: it knows nothing about the cursor or macOS.
struct KnuckleTapRecognizer: Sendable {
    private typealias Moment = TappingHandHistory.Moment

    /// The thumb on its way to the knuckle, until it is open again.
    private struct Closing {
        let startTime: TimeInterval
        let startDistance: Double
        var shortestDistance: Double
        var closestTime: TimeInterval

        var distance: Double { startDistance - shortestDistance }
    }

    private let config: KnuckleTapConfig
    private var history: TappingHandHistory
    private var closing: Closing?
    private var latestTapEndTime = -TimeInterval.infinity

    init(config: KnuckleTapConfig) {
        self.config = config
        history = TappingHandHistory(config: config)
    }

    /// `activeGesture` is what the engine decided for this picture. Returns a time only in the picture in which a tap
    /// is over: the host time of the picture that shows where to click.
    mutating func clickPictureTime(after picture: CameraPicture, activeGesture: ContinuousGesture?) -> TimeInterval? {
        let latest = history.add(picture, activeGesture: activeGesture)
        guard var closing else {
            closing = newClosing(with: latest)
            return nil
        }
        if let distance = latest.thumbToKnuckle, distance < closing.shortestDistance {
            closing.shortestDistance = distance
            closing.closestTime = latest.time
        }
        let isTooLate = latest.time - closing.closestTime > config.maxSecondsUntilOpen
            || latest.time - closing.startTime > config.maxSeconds
        let isOpen = latest.thumbToKnuckle.map { $0 - closing.shortestDistance >= config.minOpening } ?? false
        guard isOpen || isTooLate else {
            self.closing = closing
            return nil
        }
        self.closing = nil
        guard closing.distance >= config.minClosing else { return nil }
        latestTapEndTime = latest.time
        let isTap = !isTooLate
            && isQuick(closing, openTime: latest.time)
            && isPageAtRest(before: closing)
            && isHandCalm(before: closing)
            && isHandSteady(during: closing)
        return isTap ? clickPictureTime(of: closing) : nil
    }

    // MARK: Closing

    /// The closing is noticed once it is fast. It started where the thumb was still furthest away. While a thumb rests,
    /// its noise hides that picture, and an earlier one is taken.
    private func newClosing(with latest: Moment) -> Closing? {
        guard let speed = latest.closingSpeed, speed >= config.minClosingSpeed,
              let distance = latest.thumbToKnuckle else { return nil }
        let thumbs = history.moments.filter { $0.time > latestTapEndTime }.compactMap { moment in
            moment.thumbToKnuckle.map { (time: moment.time, distance: $0) }
        }
        var start = thumbs.count - 1 - config.picturesPerClosingSpeed
        guard start >= 0 else { return nil }
        while start > 0, thumbs[start - 1].distance > thumbs[start].distance - config.restingThumbNoise,
              latest.time - thumbs[start - 1].time <= config.maxSecondsToGetFast {
            start -= 1
        }
        return Closing(
            startTime: thumbs[start].time,
            startDistance: thumbs[start].distance,
            shortestDistance: distance,
            closestTime: latest.time
        )
    }

    private func moments(of closing: Closing) -> [Moment] {
        history.moments.filter { (closing.startTime...closing.closestTime).contains($0.time) }
    }

    private func clickPictureTime(of closing: Closing) -> TimeInterval {
        let moments = moments(of: closing)
        let longestDistance = moments.compactMap(\.thumbToKnuckle).max() ?? closing.startDistance
        let latestOpenMoment = moments.last {
            ($0.thumbToKnuckle ?? 0) >= longestDistance - config.closingAtClickPlace
        }
        return latestOpenMoment?.time ?? closing.startTime
    }

    // MARK: Rules

    private func isQuick(_ closing: Closing, openTime: TimeInterval) -> Bool {
        let topSpeed = moments(of: closing).compactMap(\.closingSpeed).max() ?? 0
        let hasBounced = closing.closestTime - closing.startTime <= config.maxSecondsToCloseForBounce
            && openTime - closing.closestTime <= config.maxSecondsUntilOpenForBounce
        return topSpeed >= config.minSpeedWithoutBounce || hasBounced
    }

    /// Until the tap is over, too.
    private func isPageAtRest(before closing: Closing) -> Bool {
        !history.moments.contains {
            ($0.activeGesture == .scroll || $0.activeGesture == .zoom)
                && closing.startTime - $0.time <= config.secondsAfterScrollOrZoom
        }
    }

    private func isHandCalm(before closing: Closing) -> Bool {
        let before = momentsBefore(closing)
        let speeds = before.compactMap(\.fingertipSpeed)
        return before.allSatisfy { $0.activeGesture == .point }
            && !speeds.isEmpty && speeds.allSatisfy { $0 < config.maxFingertipSpeedBefore }
    }

    /// A hidden joint rules nothing out, except in the picture that everything is measured from.
    private func isHandSteady(during closing: Closing) -> Bool {
        guard let start = momentsBefore(closing).last, let handLength = start.handLength, let palm = start.palm,
              let fingertip = start.fingertip else { return false }
        let tap = history.moments.filter { $0.time >= closing.startTime }
        return tap.allSatisfy { $0.activeGesture == .point }
            && tap.compactMap(\.indexRatio).allSatisfy { $0 > config.minIndexRatio }
            && tap.compactMap(\.palm).allSatisfy { simd_distance($0, palm) / handLength < config.maxPalmTravel }
            && moments(of: closing).compactMap(\.fingertip).allSatisfy {
                simd_distance($0, fingertip) / handLength < config.maxFingertipTravel
            }
    }

    /// The last one is the start of the closing itself.
    private func momentsBefore(_ closing: Closing) -> [Moment] {
        history.moments.filter { (0...config.secondsBefore).contains(closing.startTime - $0.time) }
    }
}
