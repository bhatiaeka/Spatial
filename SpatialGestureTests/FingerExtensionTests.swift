import simd
import Testing

struct FingerExtensionTests {
    private let thresholds = GestureConfig().fingerExtension

    @Test(arguments: [
        (1.30, FingerExtension.extended), (1.16, .extended),
        (1.14, .unclear), (1.06, .unclear),
        (1.04, .curled), (0.60, .curled)
    ])
    func comparesTheTipWithTheMiddleJoint(ratio: Double, expected: FingerExtension) {
        for finger in [Finger.index, .middle, .ring, .little] {
            let landmarks = makeFingerLandmarks([finger: ratio])
            #expect(landmarks.fingerExtension(of: finger, thresholds: thresholds) == expected)
        }
    }

    @Test(arguments: [HandJoint.wrist, .indexPIP, .indexTip])
    func aMissingJointIsUnclear(joint: HandJoint) {
        var landmarks = makeFingerLandmarks([.index: 1.3])
        landmarks[joint] = nil

        #expect(landmarks.fingerExtension(of: .index, thresholds: thresholds) == .unclear)
    }

    @Test func measuresFromTheWristWhereverTheHandIs() {
        let landmarks = makeFingerLandmarks([.index: 1.3]).mapPositions { $0 * 0.2 + SIMD2(0.9, 0.4) }

        #expect(landmarks.fingerExtension(of: .index, thresholds: thresholds) == .extended)
    }
}
