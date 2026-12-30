import Foundation
import simd

enum PointingEnd: Equatable, Sendable {
    enum LoweredBy: Equatable, Sendable { case speed, height, notSeen, jump }

    case bent, otherFinger, tooLow, notSeen, palmNotSeen, otherHand
    case lowered(LoweredBy)
    case scroll, zoom, keystroke, stopped
}

/// The cursor follows the finger, from one start until the end (F1, F5, F6, F9, F10, F15).
struct PointingSession: Sendable {
    struct Ending: Sendable {
        let reason: PointingEnd
        /// The picture whose place the cursor goes back to. `nil` leaves it where it is.
        var placeToGoBackTo: TimeInterval?
    }

    /// The cursor waits because a finger is outside its limits.
    private struct Pause {
        let since: TimeInterval
        var reason: PointingEnd
        /// Kept, because a bent finger is a lift-off whatever the others do.
        var bend: Bend?
    }

    private struct Bend {
        let placeBefore: TimeInterval?
        /// A finger with a hidden joint can count as bent too, but may be straight.
        var isCertain = false
    }

    /// Middle, ring or little finger when it was last seen.
    private struct OtherFinger {
        var seenAt: TimeInterval
        var ratio: Double
    }

    /// Fixed until pointing ends, so that neither tilting nor leaning back changes the cursor's speed. In frame heights.
    let handSize: Double

    private let config: PointingConfig
    private let cursor: any CursorMoving
    private var filter: OneEuroFilter
    private var tilt: HandTilt
    private var places: PlaceToGoBackTo
    /// False while the real pointer keeps the cursor. The hand is still watched.
    private var hasCursor = false
    /// `nil` when the way from the place before must not count.
    private var latestTip: (time: TimeInterval, position: SIMD2<Double>)?
    private var tipSeenAt: TimeInterval
    private var palmSeenAt: TimeInterval
    private var middleFinger: OtherFinger
    private var ringFinger: OtherFinger
    private var littleFinger: OtherFinger
    private var pause: Pause?

    /// `nil` if the picture shows no hand to start with.
    init?(startingWith picture: CameraPicture, handSize: Double, config: PointingConfig, cursor: any CursorMoving) {
        guard let hand = picture.smoothedHand, let handLength = hand.handSpace?.wristToMiddleMCPDistance,
              let tip = picture.unsmoothed?[.indexTip] else { return nil }
        let time = picture.hostTime
        let pose = PointingPose(hand.frameLandmarks)
        self.handSize = handSize
        self.config = config
        self.cursor = cursor
        filter = OneEuroFilter(parameters: config.smoothing, maximumGapSeconds: config.lossThatStillCountsSeconds)
        tilt = HandTilt(config: config, handLength: handLength, at: time)
        places = PlaceToGoBackTo(config: config)
        tipSeenAt = time
        palmSeenAt = time
        middleFinger = OtherFinger(seenAt: time, ratio: pose.middleRatio ?? 0)
        ringFinger = OtherFinger(seenAt: time, ratio: pose.ringRatio ?? 0)
        littleFinger = OtherFinger(seenAt: time, ratio: pose.littleRatio ?? 0)
        beginFollowing(from: filter.smooth(tip, at: Self.date(time)), indexRatio: pose.indexRatio, at: time)
    }

    /// Returns why pointing ends with this picture, or `nil` if it goes on. `fall` already knows the picture.
    mutating func update(with picture: CameraPicture, fall: PalmFall) -> Ending? {
        let time = picture.hostTime
        let jump = fall.jump(handSize: handSize)
        if let loweredBy = reasonForLowering(picture, fall: fall, jump: jump) {
            return ending(loweredBy: loweredBy, fall: fall, at: time)
        }
        if jump != nil { return Ending(reason: .otherHand) }
        let palm = picture.smoothedHand?.frameLandmarks[.middleMCP]
        if palm != nil { palmSeenAt = time }
        guard time - tipSeenAt <= config.lossThatEndsSeconds else { return Ending(reason: .notSeen) }
        guard let hand = picture.smoothedHand, let tip = picture.unsmoothed?[.indexTip] else {
            return endingWithHiddenTip(fall: fall, at: time)
        }
        tipSeenAt = time
        // The filter starts over by itself after a gap.
        let tipPosition = filter.smooth(tip, at: Self.date(time))
        let handLength = hand.handSpace?.wristToMiddleMCPDistance
        if handLength == nil, time - palmSeenAt > config.longestTiltSeconds { return Ending(reason: .palmNotSeen) }
        let isTilted = tilt.update(handLength: handLength, at: time)
        let pose = PointingPose(hand.frameLandmarks)
        updateOtherFingers(with: pose, at: time)
        if let reason = reasonToPause(pose, palm: palm, isTilted: isTilted, at: time) {
            let isBent = !isTilted && pose.isIndexBent(config: config)
            return pauseFollowing(for: reason, bentPose: isBent ? pose : nil, at: time)
        }
        pause = nil
        places.updateTip(isTipped: !isTilted && pose.isIndexShort(config: config), at: time)
        guard !isThumbAway(pose, isTilted: isTilted) else {
            // Until the thumb is back or a zoom starts.
            latestTip = nil
            return nil
        }
        followTip(to: tipPosition, indexRatio: pose.indexRatio, at: time)
        return nil
    }

    /// Ends following. The cursor stays, or goes back in one step.
    func finish(_ ending: Ending) {
        if hasCursor, let place = ending.placeToGoBackTo {
            cursor.goBack(toHostTime: place)
        } else {
            cursor.stop()
        }
    }

    /// A falling hand would take the cursor along until the key was noticed (S1).
    func endingByKeystroke(fall: PalmFall, at time: TimeInterval) -> Ending {
        guard fall.isFalling(at: time, handSize: handSize) else { return Ending(reason: .keystroke) }
        let beginning = fall.beginningOfFall(handSize: handSize) ?? time
        return Ending(reason: .keystroke, placeToGoBackTo: places.placeBeforeFall(beginningAt: beginning))
    }

    // MARK: Following

    private mutating func beginFollowing(from tip: SIMD2<Double>, indexRatio: Double?, at time: TimeInterval) {
        latestTip = (time, tip)
        // Without movement, so that this picture has a place to go back to.
        hasCursor = cursor.begin() && cursor.follow(.zero, hostTime: time)
        guard hasCursor else { return }
        places.addPicture(at: time, indexRatio: indexRatio, fingerSpeed: nil)
    }

    private mutating func followTip(to tip: SIMD2<Double>, indexRatio: Double?, at time: TimeInterval) {
        guard hasCursor else { return beginFollowing(from: tip, indexRatio: indexRatio, at: time) }
        var movement = SIMD2<Double>.zero
        var fingerSpeed: Double?
        if let latestTip, time > latestTip.time, time - latestTip.time <= config.lossThatStillCountsSeconds {
            let travel = (tip - latestTip.position) / handSize
            let speed = simd_length(travel) / (time - latestTip.time)
            fingerSpeed = speed
            // From frame space, where y goes up, to the screen, where it goes down.
            movement = SIMD2(travel.x, -travel.y) * config.pointsPerHandLength(at: speed)
        }
        latestTip = (time, tip)
        hasCursor = cursor.follow(movement, hostTime: time)
        if hasCursor {
            places.addPicture(at: time, indexRatio: indexRatio, fingerSpeed: fingerSpeed)
        } else {
            places.forgetPlaces()
        }
    }

    // MARK: Pose

    private mutating func updateOtherFingers(with pose: PointingPose, at time: TimeInterval) {
        if let ratio = pose.middleRatio { middleFinger = OtherFinger(seenAt: time, ratio: ratio) }
        if let ratio = pose.ringRatio { ringFinger = OtherFinger(seenAt: time, ratio: ratio) }
        if let ratio = pose.littleRatio { littleFinger = OtherFinger(seenAt: time, ratio: ratio) }
    }

    private func isOpen(_ finger: OtherFinger, at time: TimeInterval) -> Bool {
        finger.ratio >= config.maxOtherRatioToGoOn || time - finger.seenAt > config.secondsFingerMayBeHidden
    }

    private func reasonToPause(
        _ pose: PointingPose,
        palm: SIMD2<Double>?,
        isTilted: Bool,
        at time: TimeInterval
    ) -> PointingEnd? {
        if let palm, palm.y < config.lowestPalmHeight { return .tooLow }
        guard !isTilted else { return nil }
        // In a hand that points forward, the ring or little finger alone is often seen in the wrong place. Scrolling
        // opens the middle finger.
        let areBothOuterFingersOpen = isOpen(ringFinger, at: time) && isOpen(littleFinger, at: time)
        if isOpen(middleFinger, at: time) || areBothOuterFingersOpen { return .otherFinger }
        return pose.isIndexBent(config: config) ? .bent : nil
    }

    private func isThumbAway(_ pose: PointingPose, isTilted: Bool) -> Bool {
        if pose.isThumbOut(beyond: config.minThumbToSideWhenOutWhilePointing, handSize: handSize, config: config) {
            return true
        }
        return !isTilted && pose.isThumbNearFingertip(handSize: handSize, config: config)
    }

    // MARK: Letting go

    /// `bentPose` is `nil` if the index finger is not bent.
    private mutating func pauseFollowing(
        for reason: PointingEnd,
        bentPose: PointingPose?,
        at time: TimeInterval
    ) -> Ending? {
        latestTip = nil
        var pause = pause ?? Pause(since: time, reason: reason)
        pause.reason = reason
        if let bentPose {
            var bend = pause.bend ?? Bend(placeBefore: places.placeBeforeBend(at: time))
            bend.isCertain = bend.isCertain || bentPose.isWholeIndexSeen
            pause.bend = bend
        }
        self.pause = pause
        return ending(after: pause, at: time)
    }

    /// `nil` while the pause is still short enough to go on.
    private func ending(after pause: Pause, at time: TimeInterval) -> Ending? {
        guard time - pause.since >= config.secondsUntilEnd - 1e-6 else { return nil }
        guard let bend = pause.bend else { return Ending(reason: pause.reason) }
        return Ending(reason: .bent, placeToGoBackTo: bend.placeBefore)
    }

    /// A bent fingertip is easily hidden. If the hand falls, that decides where the cursor goes back to. The palm may
    /// still be seen then. A straight finger in a move down can lose its tip too, and must not undo the move.
    private func endingWithHiddenTip(fall: PalmFall, at time: TimeInterval) -> Ending? {
        guard let pause, let bend = pause.bend, bend.isCertain else { return nil }
        guard wasFallingWhenLastSeen(fall) else { return ending(after: pause, at: time) }
        guard time - tipSeenAt >= config.lossOfFallingHandSeconds - 1e-6 else { return nil }
        return ending(loweredBy: .notSeen, fall: fall, at: time)
    }

    private func reasonForLowering(
        _ picture: CameraPicture,
        fall: PalmFall,
        jump: PalmFall.Jump?
    ) -> PointingEnd.LoweredBy? {
        let time = picture.hostTime
        if let jump, !jump.isSameHand { return nil }
        if let speed = fall.fallSpeed(handSize: handSize), speed > config.fallSpeedThatLowers { return .speed }
        let palm = picture.smoothedHand?.frameLandmarks[.middleMCP]
        if let palm, palm.y < config.lowestPalmHeight, fall.isFalling(at: time, handSize: handSize) { return .height }
        if jump != nil { return .jump }
        guard palm == nil, picture.unsmoothed?[.indexTip] == nil else { return nil }
        guard time - max(tipSeenAt, palmSeenAt) >= config.lossOfFallingHandSeconds - 1e-6,
              wasFallingWhenLastSeen(fall) else { return nil }
        return .notSeen
    }

    /// The palm can be hidden a little earlier than the fingertip. Much earlier, it was no fall but a tilt.
    private func wasFallingWhenLastSeen(_ fall: PalmFall) -> Bool {
        tipSeenAt - palmSeenAt <= config.lossThatEndsSeconds && fall.isFalling(at: palmSeenAt, handSize: handSize)
    }

    private func ending(loweredBy reason: PointingEnd.LoweredBy, fall: PalmFall, at time: TimeInterval) -> Ending {
        var beginning = fall.beginningOfFall(handSize: handSize) ?? time
        // A palm that was still until it jumped has not moved down before. An earlier move down has nothing to do with it.
        if reason == .jump, let jump = fall.jump(handSize: handSize), !fall.isFalling(at: jump.since, handSize: handSize) {
            beginning = jump.since
        }
        return Ending(reason: .lowered(reason), placeToGoBackTo: places.placeBeforeFall(beginningAt: beginning))
    }

    /// The app's filter takes dates. Only their differences count.
    private static func date(_ hostTime: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: hostTime)
    }
}
