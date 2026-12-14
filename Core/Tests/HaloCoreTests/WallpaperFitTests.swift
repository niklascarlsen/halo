import CoreGraphics
import Testing

@testable import HaloCore

struct WallpaperFitTests {
    @Test func mapsSystemSettingsOptions() {
        #expect(WallpaperFit(scaling: 3, allowClipping: true) == .fill)
        #expect(WallpaperFit(scaling: 3, allowClipping: false) == .fit)
        #expect(WallpaperFit(scaling: 1, allowClipping: true) == .stretch)
        #expect(WallpaperFit(scaling: 2, allowClipping: true) == .center)
    }
}

struct WallpaperScaleTests {
    // A 6K square picture (as Apple's iMac pictures are) on a 14-inch MacBook Pro screen.
    let picture = CGSize(width: 6016, height: 6016)
    let laptop = CGSize(width: 3024, height: 1964)

    @Test func fillCoversTheScreen() {
        #expect(WallpaperFit.fill.scale(picture: picture, screen: laptop) == 3024.0 / 6016)
    }

    @Test func fitShowsThePictureWhole() {
        #expect(WallpaperFit.fit.scale(picture: picture, screen: laptop) == 1964.0 / 6016)
    }

    @Test func stretchNeedsTheLargerOfBothAxes() {
        #expect(WallpaperFit.stretch.scale(picture: picture, screen: laptop) == 3024.0 / 6016)
    }

    @Test func centerDrawsThePictureAtItsOwnSize() {
        #expect(WallpaperFit.center.scale(picture: picture, screen: laptop) == 1)
    }

    @Test func aSmallerPictureIsScaledUp() {
        let picture = CGSize(width: 4000, height: 2242)
        let ultrawide = CGSize(width: 5120, height: 1440)
        #expect(WallpaperFit.fill.scale(picture: picture, screen: ultrawide) == 5120.0 / 4000)
    }
}
