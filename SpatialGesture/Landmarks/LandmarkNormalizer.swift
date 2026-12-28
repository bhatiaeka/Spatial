import simd

/// Converts landmarks between Vision space, frame space and hand space (see `HandFrame`).
enum LandmarkNormalizer {
    /// Vision space to frame space. Scaling x by the aspect ratio makes distances comparable on
    /// both axes, so a 16:9 frame does not distort them.
    static func frameSpace(fromVision landmarks: HandLandmarks, aspectRatio: Double) -> HandLandmarks {
        landmarks.mapPositions { SIMD2((1.0 - $0.x) * aspectRatio, $0.y) }
    }

    /// Frame space to hand space. Returns `nil` without a wrist and middle knuckle to define the
    /// origin and scale.
    static func handSpace(
        fromFrame landmarks: HandLandmarks
    ) -> (landmarks: HandLandmarks, wristToMiddleMCPDistance: Double)? {
        guard let wrist = landmarks[.wrist], let middleMCP = landmarks[.middleMCP] else { return nil }
        let wristToMiddleMCPDistance = simd_distance(wrist, middleMCP)
        guard wristToMiddleMCPDistance > .ulpOfOne else { return nil }
        let normalized = landmarks.mapPositions { ($0 - wrist) / wristToMiddleMCPDistance }
        return (normalized, wristToMiddleMCPDistance)
    }
}
