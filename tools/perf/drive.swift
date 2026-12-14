// Drives test windows for `scenarios.sh` as a person would: brings apps to the front through
// Accessibility, and drags a window by its title bar with mouse events, as a hand on the
// trackpad does. Needs Accessibility permission for the terminal. The drag moves the pointer,
// and puts it back afterwards.
//
// Usage: swiftc -O -o build/perf/drive tools/perf/drive.swift
//        build/perf/drive front <pid>
//        build/perf/drive switch <seconds> <interval> <pid>...   (each app in turn)
//        build/perf/drive drag <seconds> <pid>   (its window, left and right at 1000 pt/s)
import AppKit

func bringToFront(_ pid: pid_t) {
    AXUIElementSetAttributeValue(
        AXUIElementCreateApplication(pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
}

func post(_ type: CGEventType, at point: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?
        .post(tap: .cghidEventTap)
}

/// The app's frontmost window, in Quartz coordinates.
func windowBounds(of pid: pid_t) -> CGRect? {
    let list =
        CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        as? [[String: Any]] ?? []
    return list.lazy
        .filter {
            $0[kCGWindowOwnerPID as String] as? pid_t == pid
                && $0[kCGWindowLayer as String] as? Int == 0
        }
        .compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap(CGRect.init) }
        .first
}

let arguments = Array(CommandLine.arguments.dropFirst())
let usage = "usage: drive front <pid> | switch <seconds> <interval> <pid>... | drag <seconds> <pid>"
guard let command = arguments.first else {
    print(usage)
    exit(1)
}
switch command {
case "front" where arguments.count == 2:
    guard let pid = pid_t(arguments[1]) else { fatalError(usage) }
    bringToFront(pid)
case "switch" where arguments.count >= 4:
    guard let seconds = Double(arguments[1]), let interval = Double(arguments[2]) else {
        fatalError(usage)
    }
    let pids = arguments[3...].compactMap { pid_t($0) }
    let end = Date.now.addingTimeInterval(seconds)
    var next = 0
    while Date.now < end {
        bringToFront(pids[next % pids.count])
        next += 1
        Thread.sleep(forTimeInterval: interval)
    }
case "drag" where arguments.count == 3:
    guard let seconds = Double(arguments[1]), let pid = pid_t(arguments[2]) else {
        fatalError(usage)
    }
    guard let bounds = windowBounds(of: pid) else { fatalError("no window of \(pid)") }
    bringToFront(pid)
    Thread.sleep(forTimeInterval: 0.3)
    let pointer = CGEvent(source: nil)?.location ?? .zero
    // The middle of the title bar.
    let grab = CGPoint(x: bounds.midX, y: bounds.minY + 14)
    let speed = 1000.0
    let span = 400.0
    let step = 0.008
    post(.leftMouseDown, at: grab)
    let start = Date.now
    var x = 0.0
    while Date.now.timeIntervalSince(start) < seconds {
        Thread.sleep(forTimeInterval: step)
        // Back and forth over `span`, at `speed`.
        let travelled = Date.now.timeIntervalSince(start) * speed
        let leg = travelled.truncatingRemainder(dividingBy: 2 * span)
        x = leg < span ? leg : 2 * span - leg
        post(.leftMouseDragged, at: CGPoint(x: grab.x + x, y: grab.y))
    }
    post(.leftMouseUp, at: CGPoint(x: grab.x + x, y: grab.y))
    CGWarpMouseCursorPosition(pointer)
default:
    print(usage)
    exit(1)
}
