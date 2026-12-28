import Foundation
import Testing

/// Camera frames arrive at 30 FPS. The hand is armed from the start.
struct PinchZoomRecognizerTests {
    private var fingers = SimulatedPinch()

    @Test(arguments: [2, 6, 40])
    mutating func spreadingFromATouchZoomsInByTheDistanceAtAnySpeed(frames: Int) {
        fingers.hold(at: 0.1)

        expect(fingers.move(to: 2.3, frames: frames), equals: pow(SimulatedPinch.factorPerHandLength, 2))
    }

    @Test(arguments: [2, 6, 40])
    mutating func closingFromApartZoomsOutByTheDistanceAtAnySpeed(frames: Int) {
        fingers.hold(at: 2.3)

        expect(fingers.move(to: 0.1, frames: frames), equals: pow(SimulatedPinch.factorPerHandLength, -2))
    }

    @Test(arguments: [(0.1, 2.3), (2.3, 0.1)])
    mutating func comingBackNeverZoomsAndTheNextStrokeDoesAgain(start: Double, end: Double) {
        fingers.hold(at: start)
        let first = fingers.move(to: end, frames: 6)
        #expect(fingers.move(to: start, frames: 4) == 1)
        #expect(fingers.isZooming)

        expect(fingers.move(to: end, frames: 6), equals: first)
    }

    @Test mutating func theNextStrokeCountsFromWhereTheFingersTurnedAround() {
        fingers.hold(at: 0.1)
        _ = fingers.move(to: 2.3, frames: 6)
        #expect(fingers.move(to: 1.1, frames: 4) == 1)

        expect(fingers.move(to: 1.6, frames: 4), equals: pow(SimulatedPinch.factorPerHandLength, 0.5))
    }

    @Test mutating func aPauseHalfwayDoesNotEndTheStroke() {
        fingers.hold(at: 0.1)
        _ = fingers.move(to: 1, frames: 4)
        #expect(fingers.hold(at: 1, frames: 30) == 1)

        expect(fingers.move(to: 2, frames: 4), equals: SimulatedPinch.factorPerHandLength)
    }

    @Test mutating func anUnsteadyHandDoesNotCreep() {
        fingers.hold(at: 0.1)
        _ = fingers.move(to: 1.5, frames: 6)
        var factor = 1.0
        for _ in 0..<100 {
            factor *= fingers.hold(at: 1.55, frames: 1) * fingers.hold(at: 1.45, frames: 1)
        }

        expect(factor, equals: pow(SimulatedPinch.factorPerHandLength, 0.05))
    }

    @Test mutating func nothingStartsBetweenTouchingAndApart() {
        fingers.hold(at: 0.8, frames: 30)
        #expect(!fingers.isZooming)
        #expect(fingers.move(to: 1.1, frames: 4) == 1)
        #expect(!fingers.isZooming)
    }

    @Test(arguments: [0.1, 2.3])
    mutating func aStartMustBeHeld(distance: Double) {
        fingers.hold(at: distance, frames: 5)
        #expect(!fingers.isZooming)

        fingers.hold(at: distance, frames: 1)
        #expect(fingers.isZooming)
    }

    @Test mutating func passingATouchOnTheWayToASpreadDoesNotZoomIn() {
        fingers.hold(at: 0.1, frames: 3)

        #expect(fingers.move(to: 1.1, frames: 3) == 1)
        #expect(!fingers.isZooming)
    }

    /// Closing can begin before the start has been held long enough.
    @Test mutating func aStrokeThatBeginsDuringTheHoldCountsInFull() {
        fingers.hold(at: 2.3, frames: 2)
        let factor = fingers.move(to: 1.3, frames: 4) * fingers.move(to: 0.1, frames: 4)

        expect(factor, equals: pow(SimulatedPinch.factorPerHandLength, -2))
    }

    @Test(arguments: [
        twoFingerPose,
        openHand,
        fist,
        [.index: 1.4, .middle: 0.8, .ring: 0.8, .little: 1.3],
        [.index: 1.4, .middle: 0.8, .ring: 1.1, .little: 0.8],
        [.index: 1.4, .middle: 0.8, .ring: 0.8]
    ] as [FingerRatios], [0.1, 2.3])
    mutating func otherAndUnclearPosesNeverStartAZoom(fingerRatios: FingerRatios, distance: Double) {
        fingers.show(fingerRatios, fingertipDistance: distance, frames: 30)

        #expect(!fingers.isZooming)
    }

    @Test mutating func aHiddenThumbNeverStartsAZoom() {
        fingers.show(spreadPinch, fingertipDistance: nil, frames: 30)

        #expect(!fingers.isZooming)
    }

    @Test mutating func aRelaxedIndexFingerFarFromTheThumbIsNotAStart() {
        fingers.show(touchingPinch, fingertipDistance: 1.5, frames: 30)

        #expect(!fingers.isZooming)
    }

    @Test(arguments: [
        (touchingPinch, 0.6, 16),
        (touchingPinch, 1.5, 19),
        (fist, 0.2, 16),
        ([.index: 1.4, .middle: 0.8, .ring: 0.8, .little: 1.1], 1.5, 19),
        (openHand, 1.5, 6),
        (nil, nil, 19)
    ] as [(FingerRatios?, Double?, Int)])
    mutating func relaxingTheHandLetsTheDirectionChange(relaxedHand: FingerRatios?, distance: Double?, frames: Int) {
        fingers.hold(at: 0.1)
        _ = fingers.move(to: 2.3, frames: 6)
        fingers.show(relaxedHand, fingertipDistance: distance, frames: frames)
        #expect(!fingers.isZooming)

        fingers.hold(at: 2.3)
        expect(fingers.move(to: 0.1, frames: 6), equals: pow(SimulatedPinch.factorPerHandLength, -2))
    }

    @Test mutating func openingTheHandAfterZoomingOutLetsTheNextTouchZoomIn() {
        fingers.hold(at: 2.3)
        _ = fingers.move(to: 0.1, frames: 6)
        fingers.show(openHand, fingertipDistance: 1.3, frames: 6)

        fingers.hold(at: 0.1)
        expect(fingers.move(to: 2.3, frames: 6), equals: pow(SimulatedPinch.factorPerHandLength, 2))
    }

    @Test mutating func relaxingTheHandRightAfterATouchDoesNotZoom() {
        fingers.hold(at: 0.1)
        fingers.show(touchingPinch, fingertipDistance: 0.6, frames: 16)

        #expect(!fingers.isZooming)
    }

    /// Between two strokes the hand can sink out of view while the fingers are still coming back.
    @Test(arguments: [0.5, 0.1])
    mutating func aHandOutOfViewIsNotARelaxedHand(returnDistance: Double) {
        fingers.hold(at: 0.1)
        let first = fingers.move(to: 2.3, frames: 6)
        #expect(fingers.move(to: 0.6, frames: 4) == 1)
        fingers.show(nil, frames: 15)
        #expect(fingers.hold(at: returnDistance, frames: 2) == 1)
        #expect(fingers.hold(at: 0.1, frames: 2) == 1)

        expect(fingers.move(to: 2.3, frames: 6), equals: first)
    }

    /// The thumb can hide the index finger so far that it looks like a fist.
    @Test mutating func aTouchThatLooksLikeAFistKeepsTheDirection() {
        fingers.hold(at: 0.1)
        let first = fingers.move(to: 2.3, frames: 6)
        fingers.show(fist, fingertipDistance: 0.1, frames: 11)
        fingers.show(nil, frames: 15)

        expect(fingers.hold(at: 0.1, frames: 1) * fingers.move(to: 2.3, frames: 6), equals: first)
    }

    /// Fingers about to touch are as bent as in a relaxed hand.
    @Test(arguments: [0.35, 0.5, 0.7])
    mutating func aPauseJustBeforeTouchingKeepsTheDirection(pauseDistance: Double) {
        fingers.hold(at: 2.3)
        let closing = fingers.move(to: pauseDistance, frames: 5)
            * fingers.hold(at: pauseDistance, frames: 12)
            * fingers.move(to: 0.1, frames: 3)
        expect(closing, equals: pow(SimulatedPinch.factorPerHandLength, -2))

        #expect(fingers.move(to: 2.3, frames: 6) == 1)
    }

    /// A hidden fingertip also looks further away than it is.
    @Test mutating func aHiddenFingertipDoesNotHoldTheZoomBack() {
        fingers.hold(at: 2.3)
        let closing = fingers.move(to: 0.9, frames: 3) * fingers.closeWithHiddenTip(at: 0.4)
        expect(closing, equals: pow(SimulatedPinch.factorPerHandLength, -1.9))
        fingers.show(hiddenTipPinch, fingertipDistance: 0.45, frames: 3)

        expect(fingers.move(to: 0.1, frames: 1), equals: pow(SimulatedPinch.factorPerHandLength, -0.1))
    }

    @Test mutating func aVerySlowPinchIsNotARelaxedHand() {
        fingers.hold(at: 2.3)

        expect(fingers.move(to: 0.1, frames: 150), equals: pow(SimulatedPinch.factorPerHandLength, -2))
    }

    @Test mutating func aBriefFlickerKeepsTheDirectionAndLosesNoMovement() {
        fingers.hold(at: 0.1)
        let before = fingers.move(to: 1.1, frames: 3)
        fingers.show(openHand, fingertipDistance: 1.3, frames: 4)
        fingers.show(nil, frames: 1)
        #expect(fingers.isZooming)

        expect(before * fingers.move(to: 2.3, frames: 3), equals: pow(SimulatedPinch.factorPerHandLength, 2))
    }

    @Test mutating func aZoomStartsOnlyOnceTheHandIsArmed() {
        fingers.isArmed = false
        fingers.hold(at: 0.1, frames: 30)
        #expect(!fingers.isZooming)

        fingers.isArmed = true
        fingers.hold(at: 0.1, frames: 1)
        #expect(fingers.isZooming)
    }

    private func expect(_ factor: Double, equals expected: Double, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(abs(factor - expected) < 0.001, sourceLocation: sourceLocation)
    }
}

/// Moves two fingertips in front of a recognizer. Strokes are measured from where the fingertips stop touching. The
/// limits that the tests depend on are set here, so tuning the app does not change them.
private struct SimulatedPinch {
    static let factorPerHandLength = 1.5

    var isArmed = true
    var isZooming: Bool { recognizer.isZooming }
    private var recognizer: PinchZoomRecognizer
    private var frameCount = 0
    private var distance = 0.0

    init() {
        var config = GestureConfig()
        config.zoom.indexExtension = FingerExtensionThresholds(extendedAboveRatio: 1.25, curledBelowRatio: 0.95)
        config.zoom.maxFistIndexRatio = 0.75
        config.zoom.maxCurledMiddleRatio = 0.9
        config.zoom.maxTouchingDistance = 0.3
        config.zoom.maxClosestTouchDistance = 0.17
        config.zoom.minApartDistance = 1.2
        config.zoom.entrySeconds = 0.15
        config.zoom.exitSeconds = 0.6
        config.zoom.openHandSeconds = 0.15
        config.zoom.relaxedRestSeconds = 0.5
        config.zoom.maxBentIndexDistance = 0.8
        config.zoom.turningDistance = 0.15
        config.zoom.restSeconds = 2.5
        config.zoom.logFactorPerHandLength = log(Self.factorPerHandLength)
        recognizer = PinchZoomRecognizer(config: config)
    }

    @discardableResult
    mutating func hold(at distance: Double, frames: Int = 10) -> Double {
        self.distance = distance
        var factor = 1.0
        for _ in 0..<frames { factor *= update(with: makePinchFrame(at: seconds, fingertipDistance: distance)) }
        return factor
    }

    mutating func move(to end: Double, frames: Int) -> Double {
        let start = distance
        var factor = 1.0
        for frame in 1...frames {
            factor *= hold(at: start + (end - start) * Double(frame) / Double(frames), frames: 1)
        }
        return factor
    }

    mutating func show(_ fingerRatios: FingerRatios?, fingertipDistance: Double? = nil, frames: Int) {
        for _ in 0..<frames {
            let frame = fingerRatios.map {
                makeHandFrame(at: seconds, fingerRatios: $0, fingertipDistance: fingertipDistance)
            }
            #expect(update(with: frame) == 1)
        }
    }

    mutating func closeWithHiddenTip(at distance: Double) -> Double {
        update(with: makeHandFrame(at: seconds, fingerRatios: hiddenTipPinch, fingertipDistance: distance))
    }

    private var seconds: TimeInterval { Double(frameCount) / 30 }

    private mutating func update(with frame: HandFrame?) -> Double {
        defer { frameCount += 1 }
        let movement = recognizer.update(with: frame, at: testStart.addingTimeInterval(seconds), isArmed: isArmed)
        return exp(movement.logFactor)
    }
}
