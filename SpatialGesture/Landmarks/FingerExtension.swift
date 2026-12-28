import simd

/// The four fingers the curl metric applies to. The thumb folds sideways, so the metric does not fit it.
enum Finger: Sendable {
    case index, middle, ring, little

    fileprivate var pip: HandJoint {
        switch self {
        case .index: .indexPIP
        case .middle: .middlePIP
        case .ring: .ringPIP
        case .little: .littlePIP
        }
    }

    fileprivate var tip: HandJoint {
        switch self {
        case .index: .indexTip
        case .middle: .middleTip
        case .ring: .ringTip
        case .little: .littleTip
        }
    }
}

/// Limits for the tip-to-wrist distance divided by the PIP-to-wrist distance.
struct FingerExtensionThresholds: Sendable {
    var extendedAboveRatio: Double
    var curledBelowRatio: Double
}

enum FingerExtension: Equatable, Sendable {
    case extended
    case curled
    /// Between the two limits, or a joint was not detected.
    case unclear
}

extension HandLandmarks {
    /// Compares distances only, so it gives the same answer in frame space and hand space.
    func fingerExtension(of finger: Finger, thresholds: FingerExtensionThresholds) -> FingerExtension {
        guard let wrist = self[.wrist], let pip = self[finger.pip], let tip = self[finger.tip] else { return .unclear }
        let tipToWristDistance = simd_distance(tip, wrist)
        let pipToWristDistance = simd_distance(pip, wrist)
        if tipToWristDistance > pipToWristDistance * thresholds.extendedAboveRatio { return .extended }
        if tipToWristDistance < pipToWristDistance * thresholds.curledBelowRatio { return .curled }
        return .unclear
    }
}
