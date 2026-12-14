// Moves a WezTerm window in steps through Accessibility and measures how far its backing's
// content (which stops `inset` points inside the backing) pokes out past the window's left
// or right edge, sampled every 2 ms. Use a test window, never one someone works in:
// `wezterm cli spawn --new-window -- sleep 900`, then its id from check-stack.swift.
// Accessibility moves are not real drags, but close enough to compare changes. The edges ahead
// keep further in than `inset` at speed (`MotionPrediction`), so it overstates there; the
// placements Halo logs at debug level give the real insets.
//
// Usage: swift tools/e2e/drag-test.swift <window id> <points per 8 ms step> <steps> [inset]
import AppKit

@_silgen_name("_AXUIElementGetWindow")
func windowID(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

let arguments = CommandLine.arguments
guard arguments.count >= 4, let target = CGWindowID(arguments[1]),
    let step = Double(arguments[2]), let steps = Int(arguments[3])
else {
    print("usage: drag-test.swift <window id> <points per step> <steps> [inset]")
    exit(1)
}
let inset = arguments.count > 4 ? Int(arguments[4]) ?? 16 : 16

guard
    let wezTerm = NSRunningApplication.runningApplications(
        withBundleIdentifier: "com.github.wez.wezterm"
    ).first
else { fatalError("WezTerm is not running") }
var windows: CFTypeRef?
AXUIElementCopyAttributeValue(
    AXUIElementCreateApplication(wezTerm.processIdentifier), kAXWindowsAttribute as CFString,
    &windows)
guard
    let window = (windows as? [AXUIElement])?.first(where: {
        var id: CGWindowID = 0
        return windowID($0, &id) == .success && id == target
    })
else { fatalError("no WezTerm window \(target)") }

var position: CFTypeRef?
AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &position)
var origin = CGPoint.zero
AXValueGetValue(position as! AXValue, .cgPoint, &origin)

nonisolated(unsafe) var moving = true
Thread.detachNewThread {
    for _ in 0..<steps {
        origin.x += step
        var value = origin
        AXUIElementSetAttributeValue(
            window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &value)!)
        usleep(8000)
    }
    usleep(100_000)
    moving = false
}

var poking: [Int] = []
while moving {
    let list =
        CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID)
        as? [[String: Any]] ?? []
    if let index = list.firstIndex(where: { $0[kCGWindowNumber as String] as? CGWindowID == target }
    ),
        index + 1 < list.count, list[index + 1][kCGWindowOwnerName as String] as? String == "Halo",
        let a = list[index][kCGWindowBounds as String] as? [String: Int],
        let b = list[index + 1][kCGWindowBounds as String] as? [String: Int]
    {
        let left = a["X"]! - (b["X"]! + inset)
        let right = (b["X"]! + b["Width"]! - inset) - (a["X"]! + a["Width"]!)
        poking.append(max(left, right))
    }
    usleep(2000)
}
let out = poking.filter { $0 > 0 }
print(
    "\(poking.count) samples, backing past the window edge in \(out.count) (max \(out.max() ?? 0) pt)"
)
