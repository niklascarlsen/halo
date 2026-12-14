// How fast Halo follows changes it gets no app or input event for, such as Mission Control
// from a hot corner. Reads the on-screen window list every 2 ms and prints, each time Halo's
// windows change, how long after the last change of other windows that was. Start it, then
// make the change, for example `open -a "Mission Control"` twice, two seconds apart.
//
// Measured on 2026-12-08 (macOS 27.2): Mission Control opening was followed after 18-56 ms,
// closing after about 100 ms, the same as with the earlier polling of the window ids. About a
// quarter second means Halo only noticed at its idle frame.
//
// Usage: swift tools/e2e/reaction-time.swift [seconds]   (default 8)
import AppKit

setvbuf(stdout, nil, _IOLBF, 0)
let seconds = CommandLine.arguments.dropFirst().first.flatMap { Double($0) } ?? 8
let start = Date.now
var lastOthers: [Int]?
var lastHalo: [String]?
var lastOthersChange: Date?

while Date.now.timeIntervalSince(start) < seconds {
    let list =
        CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    var others: [Int] = []
    var halo: [String] = []
    for window in list {
        let id = window[kCGWindowNumber as String] as? Int ?? 0
        if window[kCGWindowOwnerName as String] as? String == "Halo" {
            // Halo moves its windows as well as ordering them.
            halo.append("\(id) \(window[kCGWindowBounds as String] ?? "")")
        } else {
            others.append(id)
        }
    }
    let now = Date.now
    if let lastOthers, others != lastOthers { lastOthersChange = now }
    if let lastHalo, halo != lastHalo {
        let at = String(format: "%.3f s", now.timeIntervalSince(start))
        if let lastOthersChange {
            let delay = Int(now.timeIntervalSince(lastOthersChange) * 1000)
            print("\(at): Halo followed \(delay) ms after the other windows changed")
        } else {
            print("\(at): Halo changed with no other window changing")
        }
    }
    lastOthers = others
    lastHalo = halo
    usleep(2000)
}
