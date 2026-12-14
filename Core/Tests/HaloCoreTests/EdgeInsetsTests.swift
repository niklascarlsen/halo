import CoreGraphics
import Testing

@testable import HaloCore

struct EdgeInsetsTests {
    @Test func takesEachSideOffInCocoaCoordinates() {
        let insets = EdgeInsets(top: 1, left: 2, bottom: 3, right: 4)
        // y grows upward, so the bottom inset raises the origin.
        #expect(
            insets.inset(cocoa: CGRect(x: 0, y: 0, width: 100, height: 50))
                == CGRect(x: 2, y: 3, width: 94, height: 46))
    }

    @Test func neverSmallerThanEmpty() {
        let inset = EdgeInsets(all: 30).inset(cocoa: CGRect(x: 0, y: 0, width: 40, height: 100))
        #expect(inset.width == 0)
        #expect(inset.height == 40)
    }
}
