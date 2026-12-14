import CoreGraphics
import Testing

@testable import HaloCore

struct EdgeBandTests {
    let window = CGRect(x: 100, y: 100, width: 400, height: 300)

    func band(_ behind: [CGRect]) -> [CGRect] {
        EdgeBand.showingWindowsBehind(window: window, behind: behind, width: 16)
    }

    @Test func aWindowHiddenBehindStaysHidden() {
        #expect(band([CGRect(x: 120, y: 120, width: 300, height: 200)]).isEmpty)
        // Even one touching the band from inside.
        #expect(band([CGRect(x: 100, y: 300, width: 400, height: 100)]).isEmpty)
    }

    @Test func aWindowContinuingBelowClearsTheBottomBand() {
        // Quartz: larger y is lower. This window starts behind and goes on below.
        let regions = band([CGRect(x: 200, y: 350, width: 100, height: 200)])
        #expect(regions == [CGRect(x: 200, y: 384, width: 100, height: 16)])
    }

    @Test func aWindowOnlyOutsideClearsNothing() {
        #expect(band([CGRect(x: 600, y: 100, width: 200, height: 200)]).isEmpty)
    }

    @Test func aWindowWrappingACornerClearsBothBands() {
        let regions = band([CGRect(x: 450, y: 50, width: 200, height: 100)])
        #expect(regions.contains(CGRect(x: 450, y: 100, width: 50, height: 16)))
        #expect(regions.contains(CGRect(x: 484, y: 100, width: 16, height: 50)))
    }

    @Test func clearingStaysNearWhereTheWindowGoesOutside() {
        // A wide window behind that only sticks out at the right edge clears the right band,
        // not the bottom band it also lies under.
        let regions = band([CGRect(x: 150, y: 250, width: 400, height: 140)])
        #expect(regions == [CGRect(x: 484, y: 250, width: 16, height: 140)])
    }

    @Test func aWindowHiddenBehindStaysHiddenWhereOneFurtherBackGoesOutside() {
        // Right behind with the same frame, and a larger one further back around both.
        #expect(band([window, CGRect(x: 0, y: 0, width: 800, height: 600)]).isEmpty)
    }

    @Test func aWindowFurtherBackClearsOnlyWhereNothingInFrontCoversIt() {
        // A window behind covers the left half; one further back sticks out below and at the
        // bottom right corner.
        let regions = band([
            CGRect(x: 100, y: 100, width: 200, height: 300),
            CGRect(x: 50, y: 350, width: 500, height: 200),
        ])
        #expect(
            regions == [
                CGRect(x: 300, y: 384, width: 200, height: 16),
                CGRect(x: 484, y: 350, width: 16, height: 50),
            ])
    }

    @Test func aWindowStickingOutABitClearsNothing() {
        // Tiled almost like the window, one point further left.
        #expect(band([CGRect(x: 99, y: 100, width: 400, height: 300)]).isEmpty)
    }
}
