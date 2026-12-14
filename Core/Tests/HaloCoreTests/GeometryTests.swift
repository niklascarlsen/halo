import CoreGraphics
import Testing

@testable import HaloCore

struct GeometryTests {
    @Test func flipsAgainstThePrimaryScreen() {
        let quartz = CGRect(x: 1308, y: 56, width: 2504, height: 1328)
        let cocoa = Geometry.flipped(quartz, primaryScreenHeight: 1440)
        #expect(cocoa == CGRect(x: 1308, y: 56, width: 2504, height: 1328))
        let low = CGRect(x: 0, y: 1000, width: 100, height: 200)
        #expect(Geometry.flipped(low, primaryScreenHeight: 1440).minY == 240)
    }

    @Test func isItsOwnInverse() {
        // A laptop screen placed below a 1440 high primary.
        let rect = CGRect(x: 1894, y: 1440, width: 2056, height: 1329)
        let flipped = Geometry.flipped(rect, primaryScreenHeight: 1440)
        #expect(flipped.minY == -1329)
        #expect(Geometry.flipped(flipped, primaryScreenHeight: 1440) == rect)
    }
}
