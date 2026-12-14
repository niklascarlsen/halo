import AppKit
import Carbon.HIToolbox
import HaloCore
import Observation

/// Keeps Halo's registered hotkeys in step with the settings, and records new ones.
@Observable @MainActor
final class Shortcuts {
    /// Shortcuts that are set but do nothing, because another app has registered them.
    private(set) var refused: Set<ShortcutAction> = []

    /// The action whose new shortcut is being typed. Meanwhile none of Halo's shortcuts are
    /// registered, so pressing one of them records it rather than running it.
    private(set) var recording: ShortcutAction?

    @ObservationIgnored private var keyMonitor: Any?
    @ObservationIgnored private let hotKeys = HotKeys()
    @ObservationIgnored private let actions: [ShortcutAction: () -> Void]

    init(actions: [ShortcutAction: () -> Void]) {
        self.actions = actions
        registerAll()
    }

    func shortcut(for action: ShortcutAction) -> Shortcut? {
        Settings.shared.shortcut(for: action)
    }

    /// One shortcut does one thing: an action that had `shortcut` loses it.
    func set(_ shortcut: Shortcut?, for action: ShortcutAction) {
        if let shortcut {
            for other in ShortcutAction.allCases
            where other != action && Settings.shared.shortcut(for: other) == shortcut {
                Settings.shared.setShortcut(nil, for: other)
            }
        }
        Settings.shared.setShortcut(shortcut, for: action)
        registerAll()
    }

    /// Takes the next shortcut typed in Halo's windows for `action`. Escape cancels; a key
    /// that is not allowed alone beeps and keeps recording.
    func record(_ action: ShortcutAction) {
        stopRecording()
        recording = action
        registerAll()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // Local monitors run on the main thread.
            MainActor.assumeIsolated { self?.take(event) }
            return nil
        }
    }

    func stopRecording() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        guard recording != nil else { return }
        recording = nil
        registerAll()
    }

    private func take(_ event: NSEvent) {
        guard let action = recording else { return }
        let flags = event.modifierFlags.intersection([.control, .option, .shift, .command])
        if Int(event.keyCode) == kVK_Escape && flags.isEmpty { return stopRecording() }
        let shortcut = Shortcut(keyCode: event.keyCode, flags: flags)
        guard shortcut.isAllowed else { return NSSound.beep() }
        stopRecording()
        set(shortcut, for: action)
    }

    private func registerAll() {
        let ids = ShortcutAction.allCases.enumerated().map { (UInt32($0.offset + 1), $0.element) }
        for (id, _) in ids { hotKeys.remove(id: id) }
        guard recording == nil else { return }
        var refused: Set<ShortcutAction> = []
        for (id, action) in ids {
            guard let shortcut = shortcut(for: action), let perform = actions[action] else {
                continue
            }
            if !hotKeys.set(shortcut, id: id, action: perform) { refused.insert(action) }
        }
        self.refused = refused
    }
}
