// Prints the front of the on-screen window stack and checks Halo's invariants: every window of
// a backed app (with its child windows, the lowest of them) has a Halo backing right below it
// with the same frame (true while nothing moves), and Halo has no other windows on screen than
// backings and screen-sized dim overlays.
//
// Usage: swift tools/e2e/check-stack.swift
import AppKit

let list =
    (CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [])
    .filter { $0[kCGWindowLayer as String] as? Int == 0 }

func owner(_ window: [String: Any]) -> String {
    window[kCGWindowOwnerName as String] as? String ?? "?"
}
func id(_ window: [String: Any]) -> Int { window[kCGWindowNumber as String] as? Int ?? 0 }
func bounds(_ window: [String: Any]) -> CGRect {
    CGRect(dictionaryRepresentation: window[kCGWindowBounds as String] as! CFDictionary) ?? .zero
}

for (index, window) in list.prefix(8).enumerated() {
    let frame = bounds(window)
    print(
        "\(index). \(owner(window)) #\(id(window)) \(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height))"
    )
}

/// The apps Halo backs, by bundle id, as chosen in its menu: the owner name the window list
/// reports can differ from the app's name.
let backedBundleIDs = Set(
    UserDefaults(suiteName: "com.niklascarlsen.halo")?.stringArray(forKey: "backedApps") ?? [])
func isBacked(_ window: [String: Any]) -> Bool {
    guard let pid = window[kCGWindowOwnerPID as String] as? pid_t,
        let bundleID = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    else { return false }
    return backedBundleIDs.contains(bundleID)
}

/// The window and its child windows, which the window server orders as one (private SkyLight
/// call): a backing goes below the lowest of them.
func group(_ window: [String: Any]) -> Set<Int> {
    typealias MainConnectionID = @convention(c) () -> Int32
    typealias AssociatedWindows = @convention(c) (Int32, UInt32) -> Unmanaged<CFArray>?
    guard
        let handle = dlopen(
            "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
        let connection = dlsym(handle, "SLSMainConnectionID"),
        let associated = dlsym(handle, "SLSCopyAssociatedWindows")
    else { return [id(window)] }
    let ids =
        unsafeBitCast(associated, to: AssociatedWindows.self)(
            unsafeBitCast(connection, to: MainConnectionID.self)(), UInt32(id(window)))?
        .takeRetainedValue() as? [NSNumber]
    return Set((ids ?? []).map(\.intValue)).union([id(window)])
}

var problems: [String] = []
for (index, window) in list.enumerated() where isBacked(window) {
    let next = index + 1 < list.count ? list[index + 1] : nil
    // A child window over its parent: the backing belongs below the parent.
    if let next, id(next) != id(window), group(window).contains(id(next)) { continue }
    if next.map({ owner($0) != "Halo" || bounds($0) != bounds(window) }) ?? true {
        problems.append("\(owner(window)) #\(id(window)) has no backing right below")
    }
}
let screenSizes = NSScreen.screens.map(\.frame.size)
for window in list where owner(window) == "Halo" {
    let isBacking = list.contains {
        isBacked($0) && bounds($0) == bounds(window)
    }
    if !isBacking && !screenSizes.contains(bounds(window).size) {
        problems.append("stray Halo window #\(id(window)) \(bounds(window))")
    }
}
print(problems.isEmpty ? "OK" : problems.joined(separator: "\n"))
exit(problems.isEmpty ? 0 : 1)
