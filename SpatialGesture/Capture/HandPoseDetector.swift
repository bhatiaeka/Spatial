import CoreMedia
import Vision

/// Finds one hand in a camera frame. Synchronous, so it must run on the capture queue.
struct HandPoseDetector {
    private let request: VNDetectHumanHandPoseRequest
    private let sequenceHandler = VNSequenceRequestHandler()
    private let minJointConfidence: Float

    init(minJointConfidence: Float) {
        self.minJointConfidence = minJointConfidence
        request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 1
    }

    func detectHand(in sampleBuffer: CMSampleBuffer) throws -> DetectedHand? {
        try sequenceHandler.perform([request], on: sampleBuffer)
        guard let observation = request.results?.first else { return nil }

        var landmarks = HandLandmarks()
        for (jointName, point) in try observation.recognizedPoints(.all) where point.confidence >= minJointConfidence {
            guard let joint = HandJoint(jointName) else { continue }
            landmarks[joint] = SIMD2(point.location.x, point.location.y)
        }
        return DetectedHand(chirality: HandChirality(observation.chirality), visionLandmarks: landmarks)
    }
}

private extension HandChirality {
    init(_ chirality: VNChirality) {
        switch chirality {
        case .left: self = .left
        case .right: self = .right
        case .unknown: self = .unknown
        @unknown default: self = .unknown
        }
    }
}

private extension HandJoint {
    init?(_ name: VNHumanHandPoseObservation.JointName) {
        switch name {
        case .wrist: self = .wrist
        case .thumbCMC: self = .thumbCMC
        case .thumbMP: self = .thumbMP
        case .thumbIP: self = .thumbIP
        case .thumbTip: self = .thumbTip
        case .indexMCP: self = .indexMCP
        case .indexPIP: self = .indexPIP
        case .indexDIP: self = .indexDIP
        case .indexTip: self = .indexTip
        case .middleMCP: self = .middleMCP
        case .middlePIP: self = .middlePIP
        case .middleDIP: self = .middleDIP
        case .middleTip: self = .middleTip
        case .ringMCP: self = .ringMCP
        case .ringPIP: self = .ringPIP
        case .ringDIP: self = .ringDIP
        case .ringTip: self = .ringTip
        case .littleMCP: self = .littleMCP
        case .littlePIP: self = .littlePIP
        case .littleDIP: self = .littleDIP
        case .littleTip: self = .littleTip
        default: return nil
        }
    }
}
