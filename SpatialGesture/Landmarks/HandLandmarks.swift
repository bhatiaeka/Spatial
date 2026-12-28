import simd

/// One 2D position per joint. A joint is `nil` when it was not detected reliably.
struct HandLandmarks: Equatable, Sendable {
    private var positions = [SIMD2<Double>?](repeating: nil, count: HandJoint.allCases.count)

    subscript(joint: HandJoint) -> SIMD2<Double>? {
        get { positions[joint.rawValue] }
        set { positions[joint.rawValue] = newValue }
    }

    func mapPositions(_ transform: (SIMD2<Double>) -> SIMD2<Double>) -> HandLandmarks {
        var mapped = self
        mapped.positions = positions.map { $0.map(transform) }
        return mapped
    }
}
