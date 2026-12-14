// A window of its own to test Halo against, so no window someone works in is moved. An app
// started from a terminal may not take focus from it: `order-loops.sh` brings it to the front
// through System Events. With --child it is covered by a clear child window of the same frame, as
// some apps cover their windows: the window server orders the two as one. With --offset N it
// opens N points right of and below the usual place, so several stay apart.
//
// Usage: swiftc -o build/e2e/test-window tools/e2e/test-window.swift
//        build/e2e/test-window [--child] [--offset N] [--seconds N]
//        (quits after --seconds, default 10)
import AppKit

let arguments = CommandLine.arguments
func number(after option: String) -> Double? {
    arguments.firstIndex(of: option).flatMap { Double(arguments[$0 + 1]) }
}
let seconds = number(after: "--seconds") ?? 10
let offset = number(after: "--offset") ?? 0

let app = NSApplication.shared
app.setActivationPolicy(.regular)
// ⌘M minimizes through the Window menu, as in other apps.
let windowMenu = NSMenu(title: "Window")
windowMenu.addItem(
    withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
let windowItem = NSMenuItem()
windowItem.submenu = windowMenu
app.mainMenu = NSMenu()
app.mainMenu?.addItem(windowItem)
let window = NSWindow(
    contentRect: CGRect(x: 400 + offset, y: 300 - offset, width: 900, height: 600),
    styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
window.title = "Halo test window"
window.makeKeyAndOrderFront(nil)
if arguments.contains("--child") {
    let child = NSWindow(
        contentRect: window.frame, styleMask: .borderless, backing: .buffered, defer: false)
    child.isOpaque = false
    child.backgroundColor = .clear
    child.ignoresMouseEvents = true
    window.addChildWindow(child, ordered: .above)
}
DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { exit(0) }
app.run()
