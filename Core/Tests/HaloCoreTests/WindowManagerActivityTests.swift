import CoreGraphics
import Testing

@testable import HaloCore

struct WindowManagerActivityTests {
    let windowManager: pid_t = 7
    let ultrawide = CGRect(x: 0, y: 0, width: 5120, height: 1440)
    let wezTerm = WindowEntry(
        id: 1, pid: 5, bounds: CGRect(x: 150, y: 300, width: 1000, height: 700))
    /// WindowManager draws the desktop picture itself, far below everything.
    let wallpaper = WindowEntry(
        id: 2, pid: 7, layer: -2_147_483_624, bounds: CGRect(x: 0, y: 0, width: 5120, height: 1440))

    func windowManagerWindow(layer: Int, height: CGFloat = 1440) -> WindowEntry {
        WindowEntry(
            id: CGWindowID(100 + layer), pid: windowManager, layer: layer,
            bounds: CGRect(x: 0, y: 0, width: 5120, height: height))
    }

    func activity(_ list: [WindowEntry]) -> WindowManagerActivity? {
        WindowManagerActivity.current(in: list, windowManagerPID: windowManager)
    }

    @Test func noneWithOnlyItsWallpaper() {
        #expect(activity([wezTerm, wallpaper]) == nil)
    }

    @Test func showingDesktopWithItsOverlay() {
        let overlay = windowManagerWindow(layer: WindowManagerActivity.showDesktopOverlayLayer)
        #expect(activity([overlay, wezTerm, wallpaper]) == .showingDesktop)
    }

    @Test func missionControlFromTheGesturesFirstFrameUntilTheWindowsAreBack() {
        let spacesBar = windowManagerWindow(
            layer: WindowManagerActivity.spacesBarLayer, height: 226)
        let shield = windowManagerWindow(layer: WindowManagerActivity.exposeShieldLayer)
        // While the fingers move, and while windows fly back after leaving with the gesture.
        #expect(activity([spacesBar, wezTerm, wallpaper]) == .missionControl)
        // Shown in full.
        #expect(activity([shield, spacesBar, wezTerm, wallpaper]) == .missionControl)
        // App Exposé, which has no Spaces bar.
        #expect(activity([shield, wezTerm, wallpaper]) == .missionControl)
    }

    @Test func onlyWindowManagersWindowsCount() {
        let otherShield = WindowEntry(
            id: 8, pid: 1, layer: WindowManagerActivity.exposeShieldLayer, bounds: ultrawide)
        let otherBar = WindowEntry(
            id: 9, pid: 1, layer: WindowManagerActivity.spacesBarLayer, bounds: ultrawide)
        #expect(activity([otherShield, otherBar, wezTerm, wallpaper]) == nil)
    }
}
