import Foundation
import Testing

struct ZoomMotionTests {
    private static let refreshInterval = 1.0 / 120.0

    private var motion = ZoomMotion(config: GestureConfig())

    @Test(arguments: [2.0, 0.5])
    mutating func thePageArrivesAtTheFactorInSmallStepsAndRests(factor: Double) {
        motion.zoom(by: factor)
        let steps = advanceUntilAtRest()

        #expect(abs(steps.reduce(1) { $0 * (1 + $1) } - factor) < 0.0001)
        #expect(steps.allSatisfy { ($0 > 0) == (factor > 1) })
        #expect(steps.allSatisfy { abs($0) < 0.15 })
        #expect(Double(steps.count) * Self.refreshInterval < 0.3)
    }

    @Test mutating func stepsBetweenCameraFramesAreEven() {
        var steps: [Double] = []
        for _ in 0..<10 {
            motion.zoom(by: 1.05)
            for _ in 0..<4 { steps.append(motion.advance(bySeconds: Self.refreshInterval)) }
        }
        let steadySteps = steps.suffix(12)

        #expect(steadySteps.max()! < steadySteps.min()! * 1.6)
    }

    @Test mutating func stoppingDropsWhatIsLeft() {
        motion.zoom(by: 2)
        _ = motion.advance(bySeconds: Self.refreshInterval)
        motion.stop()

        #expect(motion.isAtRest)
        #expect(motion.advance(bySeconds: Self.refreshInterval) == 0)
    }

    private mutating func advanceUntilAtRest() -> [Double] {
        var steps: [Double] = []
        while !motion.isAtRest, steps.count < 1000 {
            steps.append(motion.advance(bySeconds: Self.refreshInterval))
        }
        return steps
    }
}
