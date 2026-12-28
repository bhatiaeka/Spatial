import simd
import Testing

struct LandmarkNormalizerTests {
    @Test func frameSpaceMirrorsAndCorrectsAspectRatio() throws {
        var vision = HandLandmarks()
        vision[.wrist] = SIMD2(0.25, 0.4)

        let frame = LandmarkNormalizer.frameSpace(fromVision: vision, aspectRatio: 2.0)

        #expect(try #require(frame[.wrist]) == SIMD2(1.5, 0.4))
        #expect(frame[.indexTip] == nil)
    }

    @Test func aspectCorrectionMakesHorizontalAndVerticalHandsMeasureTheSame() throws {
        var vertical = HandLandmarks()
        vertical[.wrist] = SIMD2(0.5, 0.3)
        vertical[.middleMCP] = SIMD2(0.5, 0.5)
        var horizontal = HandLandmarks()
        horizontal[.wrist] = SIMD2(0.5, 0.3)
        horizontal[.middleMCP] = SIMD2(0.5 + 0.2 / testAspectRatio, 0.3)

        let scales = try [vertical, horizontal].map {
            let frame = LandmarkNormalizer.frameSpace(fromVision: $0, aspectRatio: testAspectRatio)
            return try #require(LandmarkNormalizer.handSpace(fromFrame: frame)).wristToMiddleMCPDistance
        }

        #expect(abs(scales[0] - 0.2) < 1e-9)
        #expect(abs(scales[0] - scales[1]) < 1e-9)
    }

    @Test func handSpacePutsWristAtOriginAndScalesByPalmLength() throws {
        var frame = HandLandmarks()
        frame[.wrist] = SIMD2(1.0, 0.2)
        frame[.middleMCP] = SIMD2(1.0, 0.6)
        frame[.middleTip] = SIMD2(1.2, 1.0)

        let hand = try #require(LandmarkNormalizer.handSpace(fromFrame: frame))

        #expect(hand.landmarks[.wrist] == .zero)
        #expect(try simd_distance(#require(hand.landmarks[.middleMCP]), SIMD2(0, 1)) < 1e-9)
        #expect(try simd_distance(#require(hand.landmarks[.middleTip]), SIMD2(0.5, 2)) < 1e-9)
    }

    @Test func handSpaceNeedsDistinctWristAndMiddleKnuckle() {
        var wristOnly = HandLandmarks()
        wristOnly[.wrist] = SIMD2(1, 0.2)
        var coincident = wristOnly
        coincident[.middleMCP] = SIMD2(1, 0.2)

        #expect(LandmarkNormalizer.handSpace(fromFrame: wristOnly) == nil)
        #expect(LandmarkNormalizer.handSpace(fromFrame: coincident) == nil)
    }
}
