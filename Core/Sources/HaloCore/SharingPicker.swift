import CoreGraphics

/// The system's window sharing picker takes the front window under the pointer by frame
/// alone, so the dim overlay hides while it is up. See docs/macos-behavior.md, "Sharing a window".
public enum SharingPicker {
    /// Control Center has a window in the app windows' layer only while it shows the picker.
    public static func isShown(in list: [WindowEntry], controlCenterPID: pid_t) -> Bool {
        list.contains { $0.pid == controlCenterPID && $0.layer == 0 }
    }
}
