import CoreGraphics
import Foundation

/// Questions about the on-screen window list, ordered front to back as
/// `CGWindowListCopyWindowInfo` returns it.
public enum WindowStack {
    /// Smaller windows are helpers (tooltips, invisible trackers), never what the user works in.
    public static let minimumSide: CGFloat = 60

    /// An app quit with ⌘Q fades its windows out but leaves them listed; taken for the top
    /// window, one made the dimming blink. See docs/macos-behavior.md, "Quitting an app".
    static let minimumAlpha = 0.05

    /// `screen` is in Quartz coordinates.
    public static func topmost(on screen: CGRect, in list: [WindowEntry], ignoring ownPID: pid_t)
        -> WindowEntry?
    {
        list.first { entry in
            entry.pid != ownPID && isNormal(entry)
                && screen.contains(CGPoint(x: entry.bounds.midX, y: entry.bounds.midY))
        }
    }

    public static func lowest(
        of pids: Set<pid_t>, on screen: CGRect, in list: [WindowEntry], after index: Int
    ) -> WindowEntry? {
        list[(index + 1)...].last { entry in
            pids.contains(entry.pid) && isNormal(entry) && entry.bounds.intersects(screen)
        }
    }

    /// What is ordered below any window of a group lands below its lowest.
    public static func lowestIndex(
        of group: Set<CGWindowID>, from index: Int, in list: [WindowEntry]
    ) -> Int {
        list[index...].lastIndex { group.contains($0.id) } ?? index
    }

    /// When the frontmost app has none (the desktop or the menu bar was clicked), no window
    /// has focus.
    public static func hasNormalWindow(of pid: pid_t, in list: [WindowEntry]) -> Bool {
        list.contains { $0.pid == pid && isNormal($0) }
    }

    static func isNormal(_ entry: WindowEntry) -> Bool {
        entry.layer == 0 && entry.alpha >= minimumAlpha && entry.bounds.width >= minimumSide
            && entry.bounds.height >= minimumSide
    }

    public static func isImmediatelyBelow(
        _ window: CGWindowID, anchor: CGWindowID, in list: [WindowEntry]
    ) -> Bool {
        isImmediatelyBelow(window, anchor: anchor, in: list.map(\.id))
    }

    public static func isImmediatelyBelow(
        _ window: CGWindowID, anchor: CGWindowID, in ids: [CGWindowID]
    ) -> Bool {
        guard let anchorIndex = ids.firstIndex(of: anchor) else { return false }
        let next = ids.index(after: anchorIndex)
        return next < ids.endIndex && ids[next] == window
    }

    public static func isAbove(
        _ window: CGWindowID, anchor: CGWindowID, in list: [WindowEntry], onlyPassing ownPID: pid_t
    ) -> Bool {
        guard let anchorIndex = list.firstIndex(where: { $0.id == anchor }),
            let windowIndex = list.firstIndex(where: { $0.id == window }),
            windowIndex < anchorIndex
        else { return false }
        return list[(windowIndex + 1)..<anchorIndex].allSatisfy { $0.pid == ownPID }
    }

    public static func isBelow(
        _ window: CGWindowID, anchor: CGWindowID, in list: [WindowEntry], onlyPassing ownPID: pid_t
    ) -> Bool {
        guard let anchorIndex = list.firstIndex(where: { $0.id == anchor }),
            let windowIndex = list.firstIndex(where: { $0.id == window }),
            windowIndex > anchorIndex
        else { return false }
        return list[(anchorIndex + 1)..<windowIndex].allSatisfy { $0.pid == ownPID }
    }
}
