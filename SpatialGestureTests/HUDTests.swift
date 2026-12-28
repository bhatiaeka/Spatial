import CoreGraphics
import Foundation
import Testing

@MainActor
struct HUDTests {
    private let model = HUDModel(config: GestureConfig())

    @Test(arguments: [EngineState.pausedByUser, .interrupted])
    func stoppingTheCameraClearsTheHandAndIgnoresLateReadings(state: EngineState) {
        model.show(.armed)
        model.show(handReading)
        #expect(model.isHandVisible)

        model.show(state)
        #expect(!model.isHandVisible)
        #expect(model.handMotion.frameLandmarks(at: .now) == nil)

        model.show(handReading)
        #expect(!model.isHandVisible)
    }

    @Test func oneMissedDetectionKeepsTheHand() {
        model.show(.armed)
        model.show(handReading)
        model.show(.noHand(at: .now))

        #expect(model.isHandVisible)
    }

    @Test func aSteadilyTrackedHandStaysVisible() async throws {
        model.show(.armed)
        let start = ContinuousClock.now
        while ContinuousClock.now < start + .seconds(0.6) {
            model.show(handReading)
            #expect(model.isHandVisible)
            try await Task.sleep(for: .milliseconds(20))
            #expect(model.isHandVisible)
        }
    }

    @Test func theHandDisappearsWhenReadingsStop() async throws {
        model.show(.armed)
        model.show(handReading)

        try await Task.sleep(for: .seconds(1))

        #expect(!model.isHandVisible)
        model.show(handReading)
        #expect(model.isHandVisible)
    }

    @Test func windowBoundsAreFlippedToAppKitCoordinates() {
        let center = { (bounds: CGRect) in
            ActiveScreenLocator.appKitCenter(ofQuartzBounds: bounds, primaryScreenHeight: 1000)
        }

        #expect(center(CGRect(x: 0, y: 0, width: 200, height: 100)) == CGPoint(x: 100, y: 950))
        // A display above the primary one has negative Quartz coordinates.
        #expect(center(CGRect(x: 0, y: -600, width: 200, height: 100)) == CGPoint(x: 100, y: 1550))
    }

    private var handReading: HandReading {
        .hand(makeHandFrame(at: 0))
    }
}
