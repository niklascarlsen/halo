import CoreGraphics
import Testing

@testable import HaloCore

/// Window lists as measured on macOS 27.2 with the picker of a video call open, and closed.
struct SharingPickerTests {
    let controlCenter: pid_t = 9
    let appWindow = WindowEntry(
        id: 1, pid: 5, bounds: CGRect(x: 1300, y: 80, width: 2520, height: 1360))

    func controlCenterWindow(layer: Int, height: CGFloat) -> WindowEntry {
        WindowEntry(
            id: CGWindowID(200 + height), pid: controlCenter, layer: layer,
            bounds: CGRect(x: 0, y: 0, width: 5120, height: height))
    }

    func isShown(_ list: [WindowEntry]) -> Bool {
        SharingPicker.isShown(in: list, controlCenterPID: controlCenter)
    }

    @Test func shownWithItsWindows() {
        let list = [
            controlCenterWindow(layer: 499, height: 60),
            controlCenterWindow(layer: 499, height: 64),
            controlCenterWindow(layer: 0, height: 1440), appWindow,
            controlCenterWindow(layer: -1, height: 148),
        ]
        #expect(isShown(list))
    }

    @Test func notShownWithOnlyOtherAppsWindows() {
        #expect(!isShown([appWindow]))
    }

    @Test func notShownWithControlCenterWindowsOutsideTheAppWindowsLayer() {
        #expect(!isShown([controlCenterWindow(layer: 101, height: 600), appWindow]))
    }
}
