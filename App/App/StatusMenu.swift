import AppKit
import HaloCore
import Observation

/// The menu bar item and its menu, kept in step with the settings however they change.
@MainActor
final class StatusMenu: NSObject, NSMenuItemValidation {
    private let dimmer: Dimmer
    private let access: AccessibilityAccess
    /// Nil in a local build, which does not update itself.
    private let updater: Updater?
    private let updateItem = NSMenuItem(
        title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
    /// The version of an update found in the background that waits to be shown.
    private var pendingUpdate: String?
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let label = NSTextField(labelWithString: "")
    private let slider = NSSlider()
    private let wallpaperWarningItem = NSMenuItem()
    private let wallpaperWarningSeparator = NSMenuItem.separator()
    private var unreadableWallpaperScreens: [String] = []
    private let accessWarningItem = NSMenuItem(
        title: "Wallpaper Needs Accessibility", action: #selector(openAccessSettings),
        keyEquivalent: "")
    private let accessWarningSeparator = NSMenuItem.separator()
    private let enabledItem = NSMenuItem(
        title: "", action: #selector(toggleEnabled), keyEquivalent: "")
    var onEnabledChange: ((Bool) -> Void)?
    var onOpenSettings: (() -> Void)?

    init(dimmer: Dimmer, access: AccessibilityAccess, updater: Updater?) {
        self.dimmer = dimmer
        self.access = access
        self.updater = updater
        super.init()
        statusItem.button?.imagePosition = .imageLeading

        let menu = NSMenu()
        wallpaperWarningItem.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        // macOS 27 hides menu item images unless asked.
        wallpaperWarningItem.preferredImageVisibility = .visible
        wallpaperWarningItem.subtitle = "Choose it again in System Settings > Wallpaper"
        wallpaperWarningItem.target = self
        wallpaperWarningItem.action = #selector(openWallpaperSettings)
        menu.addItem(wallpaperWarningItem)
        menu.addItem(wallpaperWarningSeparator)
        accessWarningItem.image = NSImage(
            systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        accessWarningItem.preferredImageVisibility = .visible
        accessWarningItem.subtitle = "Allow Halo in System Settings > Privacy & Security"
        accessWarningItem.target = self
        menu.addItem(accessWarningItem)
        menu.addItem(accessWarningSeparator)
        enabledItem.target = self
        menu.addItem(enabledItem)
        menu.addItem(.separator())
        menu.addItem(sliderItem())
        menu.addItem(.separator())
        let settingsItem = NSMenuItem(
            title: "Settings…", action: #selector(openSettings),
            keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        // Behind Option: for bug reports, not every day.
        let diagnosticsItem = NSMenuItem(
            title: "Copy Diagnostics", action: #selector(copyDiagnostics), keyEquivalent: ",")
        diagnosticsItem.keyEquivalentModifierMask = [.command, .option]
        diagnosticsItem.isAlternate = true
        // Without an image of its own it would jump sideways when Option swaps it with Settings.
        diagnosticsItem.image = NSImage(
            systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
        diagnosticsItem.preferredImageVisibility = .visible
        diagnosticsItem.target = self
        menu.addItem(diagnosticsItem)
        if let updater {
            updateItem.target = self
            menu.addItem(updateItem)
            updater.onPendingUpdate = { [weak self] version in
                self?.pendingUpdate = version
                self?.refresh()
            }
        }
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Halo",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        statusItem.menu = menu

        showUnreadableWallpapers(on: [])
        followSettings()
    }

    func showUnreadableWallpapers(on screens: [String]) {
        unreadableWallpaperScreens = screens
        wallpaperWarningItem.title =
            "The wallpaper of \(screens.joined(separator: ", ")) cannot be read"
        wallpaperWarningItem.isHidden = screens.isEmpty
        wallpaperWarningSeparator.isHidden = screens.isEmpty
        refresh()
    }

    /// Observation reports a change before it is made, so the new values are read on the next
    /// turn of the main loop.
    private func followSettings() {
        withObservationTracking {
            refresh()
        } onChange: { [weak self] in
            Task { @MainActor in self?.followSettings() }
        }
    }

    private func refresh() {
        let settings = Settings.shared
        let needsAccess = !access.isGranted && !settings.backedApps.isEmpty
        accessWarningItem.isHidden = !needsAccess
        accessWarningSeparator.isHidden = !needsAccess
        let percent = "\(DimLevel.percent(settings.dimIntensity)) %"
        enabledItem.title = settings.isEnabled ? "Turn Halo Off" : "Turn Halo On"
        updateItem.title = pendingUpdate.map { "Install Halo \($0)…" } ?? "Check for Updates…"
        label.stringValue = "Dimming: \(percent)"
        slider.doubleValue = settings.dimIntensity
        let button = statusItem.button
        let symbol =
            unreadableWallpaperScreens.isEmpty && !needsAccess
            ? NSImage(named: "MenuBarSymbol")
            : NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil)
        button?.image = symbol.flatMap { Self.withDot($0, if: pendingUpdate != nil) }
        // With the symbol alone, a dimmed symbol says Halo is off.
        button?.appearsDisabled = !settings.isEnabled && !settings.showsLevelInMenuBar
        let title = !settings.showsLevelInMenuBar ? "" : settings.isEnabled ? percent : "Off"
        // Monospaced digits keep the item's width steady as the level changes.
        button?.attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.monospacedDigitSystemFont(
                    ofSize: NSFont.systemFontSize, weight: .regular)
            ])
    }

    /// Black on a template image, which the menu bar tints like the symbol.
    private static func withDot(_ symbol: NSImage, if withDot: Bool) -> NSImage {
        symbol.accessibilityDescription = "Halo"
        guard withDot else { return symbol }
        let size = symbol.size
        let dot: CGFloat = 5
        let image = NSImage(
            size: NSSize(width: size.width + dot / 2, height: size.height), flipped: false
        ) { _ in
            symbol.draw(in: NSRect(origin: .zero, size: size))
            NSColor.black.set()
            NSBezierPath(
                ovalIn: NSRect(
                    x: size.width - dot / 2, y: size.height - dot, width: dot, height: dot)
            ).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Halo, update available"
        return image
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem !== updateItem || updater?.canCheckForUpdates ?? false
    }

    @objc private func copyDiagnostics() {
        Diagnostics.copy(
            accessibilityGranted: access.isGranted,
            unreadableWallpaperScreens: unreadableWallpaperScreens)
    }

    @objc private func checkForUpdates() {
        updater?.checkForUpdates()
    }

    private func sliderItem() -> NSMenuItem {
        slider.minValue = 0
        slider.maxValue = 1
        slider.numberOfTickMarks = DimLevel.stepCount + 1
        slider.allowsTickMarkValuesOnly = true
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(sliderChanged)
        slider.setAccessibilityLabel("Dimming")
        slider.frame = CGRect(x: 20, y: 6, width: 200, height: 24)
        label.frame = CGRect(x: 20, y: 34, width: 200, height: 18)
        label.font = .menuFont(ofSize: 0)
        let container = NSView(frame: CGRect(x: 0, y: 0, width: 240, height: 58))
        container.addSubview(label)
        container.addSubview(slider)
        let item = NSMenuItem()
        item.view = container
        return item
    }

    @objc private func sliderChanged(_ slider: NSSlider) {
        dimmer.intensity = slider.doubleValue
    }

    @objc private func openWallpaperSettings() {
        guard
            let url = URL(
                string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")
        else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func openAccessSettings() {
        access.openSystemSettings()
    }

    @objc private func toggleEnabled() {
        onEnabledChange?(!Settings.shared.isEnabled)
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }
}
