import CoreGraphics
import Testing

struct WindowFinderTests {
    /// On the main display, and on displays above, below and to the left of it.
    @Test(arguments: [
        (CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 1117)), (CGPoint(x: 10, y: 1117), CGPoint(x: 10, y: 0)),
        (CGPoint(x: 10, y: -300), CGPoint(x: 10, y: 1417)), (CGPoint(x: -20, y: 1300), CGPoint(x: -20, y: -183))
    ])
    func appKitCountsFromTheBottomOfTheMainDisplay(_ quartzPlace: CGPoint, _ appKitPlace: CGPoint) {
        #expect(WindowFinder.appKitPlace(ofQuartzPlace: quartzPlace, mainDisplayHeight: 1117) == appKitPlace)
    }
}
