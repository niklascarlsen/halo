import AppKit
import HaloCore

extension WindowEntry {
    /// Every on-screen window, front to back.
    static func onScreen() -> [WindowEntry] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]]
        return (list ?? []).compactMap(WindowEntry.init(info:))
    }

    static func onScreen(_ id: CGWindowID) -> WindowEntry? {
        let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]]
        guard let info = list?.first, info[kCGWindowIsOnscreen as String] as? Bool == true else {
            return nil
        }
        return WindowEntry(info: info)
    }
}
