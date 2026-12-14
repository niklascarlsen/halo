import AppKit
import ApplicationServices
import HaloCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let dimmer = Dimmer()
    private let backings = BackingTracker()
    private let frameLoop = FrameLoop()
    private let windowEvents = WindowEvents()
    private var isScreenAsleep = false
    private var isSessionActive = true
    private let activity = ActivityMonitor()
    private var lastWindowList: [WindowEntry] = []
    private var orderLoop = OrderLoop()
    /// So a loop that other windows interrupt now and then is logged only once.
    private var loggedOrderLoops: Set<[CGWindowID]> = []
    private var shortcuts: Shortcuts?
    private var statusMenu: StatusMenu?
    private var settingsWindow: SettingsWindow?
    private let access = AccessibilityAccess()
    private let updater = Updater(
        version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0")

    func applicationDidFinishLaunching(_: Notification) {
        setUpMainMenu()
        let shortcuts = Shortcuts(actions: [
            .toggle: { [weak self] in self?.apply(isEnabled: !Settings.shared.isEnabled) },
            .dimMore: { [weak self] in self?.dimmer.adjust(bySteps: 1) },
            .dimLess: { [weak self] in self?.dimmer.adjust(bySteps: -1) },
        ])
        self.shortcuts = shortcuts
        settingsWindow = SettingsWindow(
            dimmer: dimmer, backings: backings, shortcuts: shortcuts, access: access)
        let menu = StatusMenu(dimmer: dimmer, access: access, updater: updater)
        statusMenu = menu
        menu.onEnabledChange = { [weak self] in self?.apply(isEnabled: $0) }
        menu.onOpenSettings = { [weak self] in self?.settingsWindow?.show() }
        // A new level would not show while Halo is off.
        dimmer.onIntensityChange = { [weak self] in
            if !Settings.shared.isEnabled { self?.apply(isEnabled: true) }
        }
        dimmer.start()
        frameLoop.onFrame = { [weak self] in self?.frame() ?? false }
        frameLoop.onOrderChange = { [weak self] in self?.backings.follow(order: $0) }
        frameLoop.start()
        windowEvents.onChange = { [weak self] in self?.frameLoop.wake() }
        frameLoop.pollsWindowIDs = !windowEvents.start()
        activity.onActivity = { [weak self] in self?.frameLoop.wake() }
        activity.onMinimizeShortcut = { [weak self] in self?.backings.minimizeShortcutPressed() }
        activity.start()
        backings.onActivity = { [weak self] in self?.frameLoop.wake() }
        backings.onUnreadableWallpapersChange = { [weak self] in
            guard let self else { return }
            menu.showUnreadableWallpapers(on: backings.unreadableWallpaperScreens)
        }
        Log.app.notice("launched, accessibility granted: \(self.access.isGranted)")
        access.onChange = { [weak self] granted in
            if granted { self?.startFollowingWindows() } else { self?.backings.stop() }
        }
        access.start()
        if access.isGranted { startFollowingWindows() }
        watchScreensAndSession()
        apply(isEnabled: Settings.shared.isEnabled)
        if Settings.shared.isFirstLaunchAtLoginOffer() {
            // After launching, so Halo dims while the question is up.
            DispatchQueue.main.async { Self.askToOpenAtLogin() }
        }
    }

    private func startFollowingWindows() {
        backings.start()
        activity.watchKeysAndGestures()
    }

    /// Opening Halo again opens Settings: the menu bar item may be hidden or behind the notch.
    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        settingsWindow?.show()
        return false
    }

    /// Never shown for a menu bar agent, but gives the settings window ⌘W and ⌘Q.
    private func setUpMainMenu() {
        let appMenu = NSMenu(title: "Halo")
        appMenu.addItem(
            withTitle: "Quit Halo", action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let mainMenu = NSMenu()
        for menu in [appMenu, windowMenu] {
            let item = NSMenuItem()
            item.submenu = menu
            mainMenu.addItem(item)
        }
        NSApp.mainMenu = mainMenu
    }

    private static func askToOpenAtLogin() {
        let alert = NSAlert()
        alert.messageText = "Open Halo at login?"
        alert.informativeText =
            "Halo then dims from the moment you log in. You can change this in Settings."
        alert.addButton(withTitle: "Open at Login")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { LaunchAtLogin.set(true) }
    }

    private func apply(isEnabled: Bool) {
        Settings.shared.isEnabled = isEnabled
        backings.isActive = isEnabled
        updatePause()
        if !isEnabled { dimmer.hide() }
    }

    /// Nobody sees the screens while they sleep or another user has the Mac.
    private func watchScreensAndSession() {
        let center = NSWorkspace.shared.notificationCenter
        let changes: [(Notification.Name, @MainActor @Sendable (AppDelegate) -> Void)] = [
            (NSWorkspace.screensDidSleepNotification, { $0.isScreenAsleep = true }),
            (NSWorkspace.screensDidWakeNotification, { $0.isScreenAsleep = false }),
            (NSWorkspace.sessionDidResignActiveNotification, { $0.isSessionActive = false }),
            (NSWorkspace.sessionDidBecomeActiveNotification, { $0.isSessionActive = true }),
        ]
        for (name, change) in changes {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    change(self)
                    // Notice, not info, so it is kept on disk.
                    Log.app.notice("\(name.rawValue, privacy: .public)")
                    self.updatePause()
                }
            }
        }
    }

    private func updatePause() {
        frameLoop.isPaused = !Settings.shared.isEnabled || isScreenAsleep || !isSessionActive
    }

    /// Returns whether the list changed, Halo's own corrections included, so the loop runs on
    /// until everything has settled.
    private func frame() -> Bool {
        let list = WindowEntry.onScreen()
        defer { lastWindowList = list }
        reportOrderLoops(in: list)
        // The loop keeps running while WindowManager animates, to catch the moment it is done.
        let windowManagerActivity = WindowManagerAnimation.current(in: list)
        backings.update(list, windowManagerActivity: windowManagerActivity)
        if SharingPickerWindows.isShown(in: list) {
            // The picker would take the dim overlay for the window under the pointer.
            dimmer.hide()
        } else {
            let undimmedWindows = dimmer.update(
                list, backingNumbers: backings.backingNumbers,
                focusedPID: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                isWindowManagerAnimating: windowManagerActivity != nil)
            // A backing dims its edge only to blend in with the dimmed desktop around its window.
            backings.updateDim(
                intensity: dimmer.dimsDesktop ? dimmer.intensity : 0,
                undimmedWindows: undimmedWindows)
        }
        // Window orders otherwise wait for AppKit's next update, a refresh away.
        CATransaction.flush()
        return windowManagerActivity != nil || list != lastWindowList
    }

    /// Logs Halo ordering a window again and again that the window server will not put where
    /// Halo wants it. See docs/testing.md, "Order loops".
    private func reportOrderLoops(in list: [WindowEntry]) {
        let ownPID = getpid()
        let orders = OverlayWindow.takeOrders()
        let looping = orderLoop.look(
            others: list.filter { $0.pid != ownPID }, ordered: Set(orders.keys))
        func describe(_ id: CGWindowID) -> String {
            guard let entry = list.first(where: { $0.id == id }) else {
                return "#\(id) (off screen)"
            }
            let app = NSRunningApplication(processIdentifier: entry.pid)
            return "#\(id) \(app?.bundleIdentifier ?? "pid \(entry.pid)") \(entry.bounds)"
        }
        for id in looping {
            guard let order = orders[id],
                loggedOrderLoops.insert([id, CGWindowID(order.relativeTo)]).inserted
            else { continue }
            let front = list.prefix(6).map { describe($0.id) }.joined(separator: ", ")
            Log.app.error(
                "order loop: Halo window \(describe(id), privacy: .public) ordered \(order.place == .above ? "above" : "below", privacy: .public) \(describe(CGWindowID(order.relativeTo)), privacy: .public) on \(OrderLoop.limit) looks in a row with nothing else changing; front: \(front, privacy: .public)"
            )
        }
    }
}
