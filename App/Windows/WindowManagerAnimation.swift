import AppKit
import HaloCore

/// Whether WindowManager has taken the windows over (`WindowManagerActivity`). Meanwhile the
/// list reports the frames it animates the windows through.
@MainActor
enum WindowManagerAnimation {
    private static var windowManager: NSRunningApplication?

    static func current(in list: [WindowEntry]) -> WindowManagerActivity? {
        if windowManager?.isTerminated ?? true {
            windowManager =
                NSRunningApplication.runningApplications(
                    withBundleIdentifier: "com.apple.WindowManager"
                ).first
        }
        guard let pid = windowManager?.processIdentifier else { return nil }
        return WindowManagerActivity.current(in: list, windowManagerPID: pid)
    }
}
