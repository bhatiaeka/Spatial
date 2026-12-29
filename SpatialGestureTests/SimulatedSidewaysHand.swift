import Foundation
import simd
import Testing

/// A hand in the two-finger pose that swipes to the side in front of the engine, at 30 camera frames per second. Sides
/// are 1 for the user's right and -1 for the left.
struct SimulatedSidewaysHand {
    static let strokeLength = 1.8
    private static let palmHeight = 0.6
    private static let handScale = 0.2

    let page = ScrollRecorder()
    let engine: GestureEngine
    /// Of the fingertips from the knuckle, in hand lengths.
    var tipOffset = SIMD2(0, 0.6)
    private var frameCount = 0

    init() {
        engine = GestureEngine(config: GestureConfig(), pageScroller: page, pageZoomer: ZoomRecorder())
    }

    mutating func startScrolling() async {
        await engine.handle(.trackingEnabled(at: testStart))
        await rest(frames: 12)
        #expect(await engine.state == .activeContinuous(.scroll))
    }

    mutating func stroke(to side: Double, frames: Int = 4) async {
        await moveFingertips(by: SIMD2(Self.strokeLength * side, 0), frames: frames)
    }

    mutating func comeBack(from side: Double, frames: Int) async {
        await stroke(to: -side, frames: frames)
    }

    /// The camera loses the hand on the first frames of the way back.
    mutating func comeBack(from side: Double, frames: Int, hiddenFrames: Int) async {
        await disappear(frames: hiddenFrames)
        let framesInSight = frames - hiddenFrames
        tipOffset.x -= Self.strokeLength * side * Double(hiddenFrames) / Double(frames)
        await moveFingertips(
            by: SIMD2(-Self.strokeLength * side * Double(framesInSight) / Double(frames), 0),
            frames: framesInSight
        )
    }

    mutating func moveFingertips(by travel: SIMD2<Double>, frames: Int) async {
        for _ in 0..<frames {
            tipOffset += travel / Double(frames)
            await show(tipOffset: tipOffset)
        }
    }

    /// Speeds up and slows down again, as a real hand does.
    mutating func flick(by travel: SIMD2<Double>, frames: Int) async {
        let start = tipOffset
        for frame in 1...frames {
            tipOffset = start + travel * simd_smoothstep(0, 1, Double(frame) / Double(frames))
            await show(tipOffset: tipOffset)
        }
    }

    mutating func rest(frames: Int) async {
        await moveFingertips(by: .zero, frames: frames)
    }

    mutating func disappear(frames: Int) async {
        for _ in 0..<frames {
            await engine.handle(.handReading(.noHand(at: testStart.addingTimeInterval(Double(frameCount) / 30))))
            frameCount += 1
        }
    }

    /// Brings the fingers back slowly while the whole hand sinks, and leaves it there. Heights are fractions of the
    /// camera frame.
    mutating func sink(toPalmHeight palmHeight: Double, from side: Double) async {
        for step in 1...20 {
            tipOffset.x -= Self.strokeLength * side / 20
            let sunkBy = (Self.palmHeight - palmHeight) * Double(step) / 20
            await show(tipOffset: tipOffset, palmShift: SIMD2(0, -sunkBy / Self.handScale))
        }
    }

    mutating func rest(atPalmHeight palmHeight: Double, frames: Int) async {
        for _ in 0..<frames {
            await show(tipOffset: tipOffset, palmShift: SIMD2(0, (palmHeight - Self.palmHeight) / Self.handScale))
        }
    }

    mutating func touchFingertips(atPalmHeight palmHeight: Double, frames: Int) async {
        for _ in 0..<frames {
            await engine.handle(.handReading(.hand(makePinchFrame(
                at: Double(frameCount) / 30,
                fingertipDistance: 0.1,
                palmHeight: palmHeight
            ))))
            frameCount += 1
        }
    }

    /// Fingers that lean far to the side point at the camera, which hides the pose. `palmShift` is how far
    /// the whole hand has moved, in hand lengths.
    mutating func show(
        tipOffset: SIMD2<Double>,
        middleTipOffset: SIMD2<Double>? = nil,
        palmShift: SIMD2<Double> = .zero
    ) async {
        await engine.handle(.handReading(.hand(makeHandFrame(
            at: Double(frameCount) / 30,
            palmFraction: SIMD2(0.5, Self.palmHeight) + palmShift * Self.handScale / SIMD2(testAspectRatio, 1),
            handScale: Self.handScale,
            fingerRatios: abs(tipOffset.x) < 0.5 ? twoFingerPose : [:],
            indexTipOffset: tipOffset.y,
            indexTipSideOffset: tipOffset.x,
            middleTipOffset: middleTipOffset ?? tipOffset
        ))))
        frameCount += 1
    }
}
