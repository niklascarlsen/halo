import AppKit
import Carbon.HIToolbox

/// Calls `onActivity` when the user does something that may raise, move or reveal windows.
@MainActor
final class ActivityMonitor {
    var onActivity: (() -> Void)?
    var onMinimizeShortcut: (() -> Void)?
    private var mouseMonitor: Any?
    private var keyMonitor: Any?
    private var dockGestureTap: CFMachPort?

    /// Dock control events from trackpad gestures; not in the public `CGEventType` enum.
    private static let dockControlEventType = 30

    func start() {
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
            .leftMouseDown, .leftMouseDragged, .leftMouseUp, .rightMouseDown, .otherMouseDown,
        ]) { [weak self] _ in
            MainActor.assumeIsolated { self?.onActivity?() }
        }
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification,
            NSWorkspace.didWakeNotification,
        ] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.onActivity?() }
            }
        }
    }

    /// Needs Accessibility. The Mission Control gesture sends only Dock control events, which an
    /// event tap sees (docs/macos-behavior.md, "Mission Control, App Exposé and show desktop").
    func watchKeysAndGestures() {
        guard keyMonitor == nil else { return }
        let shortcutModifiers: NSEvent.ModifierFlags = [.command, .control, .option]
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Plain typing never rearranges windows.
            guard !event.modifierFlags.isDisjoint(with: shortcutModifiers) else { return }
            let isMinimize =
                event.keyCode == UInt16(kVK_ANSI_M)
                && event.modifierFlags.intersection([.command, .control, .option, .shift])
                    == .command
            MainActor.assumeIsolated {
                if isMinimize { self?.onMinimizeShortcut?() }
                self?.onActivity?()
            }
        }
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                eventsOfInterest: CGEventMask(1) << Self.dockControlEventType,
                callback: dockGestureCallback,
                userInfo: Unmanaged.passUnretained(self).toOpaque())
        else {
            Log.app.error("could not listen for Dock gestures")
            return
        }
        CFRunLoopAddSource(
            CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        dockGestureTap = tap
    }

    fileprivate func handleDockGesture(_ type: CGEventType) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let dockGestureTap { CGEvent.tapEnable(tap: dockGestureTap, enable: true) }
            return
        }
        onActivity?()
    }
}

/// The tap's run loop source is on the main run loop.
private func dockGestureCallback(
    _: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let refcon {
        let monitor = Unmanaged<ActivityMonitor>.fromOpaque(refcon)
        MainActor.assumeIsolated { monitor.takeUnretainedValue().handleDockGesture(type) }
    }
    return Unmanaged.passUnretained(event)
}
