import Foundation

/// Shows hands to the tap rules alone, as if the engine had decided what a test wants it to decide.
struct TapWatcher {
    struct Tap {
        /// The picture that the click belongs to.
        let clickPictureTime: TimeInterval
        let endTime: TimeInterval
    }

    var activeGesture: ContinuousGesture? = .point
    private(set) var taps: [Tap] = []
    /// When the next picture is taken.
    private(set) var time: TimeInterval = 100
    private var recognizer = KnuckleTapRecognizer(config: KnuckleTapConfig())
    private var random = SeededRandom(seed: 1)

    /// `hand` gets how much of the time is over, from 0 to 1.
    mutating func show(for seconds: TimeInterval, _ hand: (Double) -> SimulatedHand) {
        let count = Int((seconds / SimulatedMac.secondsPerPicture).rounded())
        for number in 0..<count {
            let detected = hand(Double(number) / Double(count)).detected(noise: 0.0007, random: &random)
            let picture = CameraPicture(
                reading: .noHand(at: Date(timeIntervalSinceReferenceDate: time)),
                hostTime: time,
                unsmoothed: LandmarkNormalizer.frameSpace(
                    fromVision: detected.visionLandmarks,
                    aspectRatio: testAspectRatio
                )
            )
            if let clickPictureTime = recognizer.clickPictureTime(after: picture, activeGesture: activeGesture) {
                taps.append(Tap(clickPictureTime: clickPictureTime, endTime: time))
            }
            time += SimulatedMac.secondsPerPicture
        }
    }

    /// Nothing is seen.
    mutating func skip(for seconds: TimeInterval) {
        time += seconds
    }

    mutating func rest(for seconds: TimeInterval = 0.7, _ hand: SimulatedHand = pointingHand) {
        show(for: seconds) { _ in hand }
    }

    /// Moves the thumb tip on the straight line to the knuckle. 1 is where it rests, and 0 is the knuckle.
    mutating func moveThumb(for seconds: TimeInterval, _ distance: (Double) -> Double) {
        show(for: seconds) { share in pointingHand.with { $0.thumb *= distance(share) } }
    }

    /// To the knuckle and back. `change` is for what else the hand does.
    mutating func tap(
        by closing: Double = 0.35,
        for seconds: TimeInterval = 0.27,
        _ change: (Double, inout SimulatedHand) -> Void = { _, _ in }
    ) {
        show(for: seconds) { share in
            pointingHand.with {
                $0.thumb *= 1 - closing / 0.403 * sin(.pi * share)
                change(share, &$0)
            }
        }
    }
}
