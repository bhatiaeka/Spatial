import AVFoundation

enum BuiltInCamera {
    /// `AVCaptureDevice.default(for: .video)` can return an iPhone, and a Continuity Camera can also
    /// present itself as a built-in wide-angle camera, so both have to be ruled out here.
    static func find() -> AVCaptureDevice? {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera],
            mediaType: .video,
            position: .unspecified
        ).devices.first { !$0.isContinuityCamera }
    }
}
