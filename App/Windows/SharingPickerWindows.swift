import AppKit
import HaloCore

@MainActor
enum SharingPickerWindows {
    private static var controlCenter: NSRunningApplication?

    static func isShown(in list: [WindowEntry]) -> Bool {
        if controlCenter?.isTerminated ?? true {
            controlCenter =
                NSRunningApplication.runningApplications(
                    withBundleIdentifier: "com.apple.controlcenter"
                ).first
        }
        guard let pid = controlCenter?.processIdentifier else { return false }
        return SharingPicker.isShown(in: list, controlCenterPID: pid)
    }
}
