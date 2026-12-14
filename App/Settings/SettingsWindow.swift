import AppKit
import SwiftUI

/// The settings window, one tab per part of Halo, over Liquid Glass. Made on first use and
/// kept, so it opens on the tab it was left on.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let dimmer: Dimmer
    private let backings: BackingTracker
    private let shortcuts: Shortcuts
    private let access: AccessibilityAccess
    private var window: NSWindow?
    /// Keeps a declined reopen from being retried in a loop.
    private var lastReopen: Date?

    init(
        dimmer: Dimmer, backings: BackingTracker, shortcuts: Shortcuts,
        access: AccessibilityAccess
    ) {
        self.dimmer = dimmer
        self.backings = backings
        self.shortcuts = shortcuts
        self.access = access
        super.init()
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        // Halo is a menu bar agent, so it must activate itself to bring a window forward.
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // Nothing starts focused: a focus ring on the first shortcut would read as recording.
        window.makeFirstResponder(nil)
        // macOS declines the activation when no click went to Halo, as when opened from a
        // terminal; reopening through Launch Services is honored (`applicationShouldHandleReopen`).
        Task {
            try? await Task.sleep(for: .seconds(0.1))
            reopenIfNotActive()
        }
    }

    /// A half-recorded shortcut would keep Halo's shortcuts off. Deactivating hands the keyboard
    /// back to the app in front before; `hide` would hide the dim overlays too.
    func windowWillClose(_: Notification) {
        shortcuts.stopRecording()
        NSApp.deactivate()
    }

    private func reopenIfNotActive() {
        guard !NSApp.isActive, lastReopen.map({ Date.now.timeIntervalSince($0) > 2 }) ?? true
        else { return }
        Log.app.info("settings: activation declined, reopening Halo")
        lastReopen = Date.now
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
    }

    private func makeWindow() -> NSWindow {
        let tabs = SettingsTabs()
        tabs.tabStyle = .toolbar
        tabs.addTabViewItem(tab(GeneralSettings(), label: "General", symbol: "gearshape"))
        tabs.addTabViewItem(
            tab(
                DimmingSettings(dimmer: dimmer), label: "Dimming",
                symbol: "circle.lefthalf.filled"))
        tabs.addTabViewItem(
            tab(
                DesktopPictureSettings(backings: backings, access: access),
                label: "Wallpaper",
                symbol: "photo"))
        tabs.addTabViewItem(
            tab(ShortcutSettings(shortcuts: shortcuts), label: "Shortcuts", symbol: "command"))
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.toolbarStyle = .preference
        // Each tab draws Liquid Glass behind itself, reaching under the toolbar.
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }

    private func tab(_ view: some View, label: String, symbol: String) -> NSTabViewItem {
        let controller = NSHostingController(rootView: view)
        // The window shows the selected tab's title, takes its size and animates between them.
        controller.title = label
        controller.sizingOptions = .preferredContentSize
        let item = NSTabViewItem(viewController: controller)
        item.label = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        return item
    }
}
