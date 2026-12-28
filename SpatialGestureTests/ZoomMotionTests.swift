import Foundation
import Testing

struct ZoomMotionTests {
    private static let refreshInterval = 1.0 / 120.0

    private var motion = ZoomMotion(config: GestureConfig())

    @Test(arguments: [2.0, 0.5])
    mutating func thePageArrivesAtTheFactorInSmallStepsAndRests(factor: Double) {
        motion.follow(ZoomMovement(logFactor: log(factor)))
        let steps = advanceUntilAtRest()

        #expect(abs(steps.reduce(1) { $0 * (1 + $1) } - factor) < 0.0001)
        #expect(steps.allSatisfy { ($0 > 0) == (factor > 1) })
        #expect(steps.allSatisfy { abs($0) < 0.15 })
        #expect(Double(steps.count) * Self.refreshInterval < 0.3)
    }

    @Test mutating func stepsBetweenCameraFramesAreEven() {
        var steps: [Double] = []
        for _ in 0..<10 {
            motion.follow(ZoomMovement(logFactor: 0.05))
            for _ in 0..<4 { steps.append(motion.advance(bySeconds: Self.refreshInterval)) }
        }
        let steadySteps = steps.suffix(12)

        #expect(steadySteps.max()! < steadySteps.min()! * 1.6)
    }

    @Test mutating func stoppingDropsWhatIsLeft() {
        motion.follow(ZoomMovement(logFactor: 0.7, glideLogFactorPerSecond: 2))
        _ = motion.advance(bySeconds: Self.refreshInterval)
        motion.stop()

        #expect(motion.isAtRest)
        #expect(motion.advance(bySeconds: Self.refreshInterval) == 0)
    }

    @Test(arguments: [1.0, -1.0])
    mutating func afterAFastStrokeTheZoomGlidesOnAndSlowsDown(direction: Double) {
        motion.follow(ZoomMovement(logFactor: 0.1 * direction, glideLogFactorPerSecond: 2))
        let steps = advanceUntilAtRest()
        let glide = steps.dropFirst(30)

        #expect(log(steps.reduce(1) { $0 * (1 + $1) }) * direction > 0.4)
        #expect(zip(glide, glide.dropFirst()).allSatisfy { abs($1) < abs($0) })
        #expect(Double(steps.count) * Self.refreshInterval < 1.2)
    }

    @Test mutating func movingTheOtherWayStopsTheGlideAtOnce() {
        motion.follow(ZoomMovement(logFactor: 0.1, glideLogFactorPerSecond: 2))
        for _ in 0..<30 { _ = motion.advance(bySeconds: Self.refreshInterval) }
        motion.follow(ZoomMovement(logFactor: -0.1))

        #expect(advanceUntilAtRest().allSatisfy { $0 <= 0 })
    }

    private mutating func advanceUntilAtRest() -> [Double] {
        var steps: [Double] = []
        while !motion.isAtRest, steps.count < 1000 {
            steps.append(motion.advance(bySeconds: Self.refreshInterval))
        }
        return steps
    }
}
