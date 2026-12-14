import AppKit
import ApplicationServices
import HaloCore

/// Keeps a `BackingWindow` directly below every window of the apps backed in Settings.
/// Accessibility notifications react early; the per-frame `verify` catches what they miss.
@MainActor
final class BackingTracker {
    private var backedApps: Set<String> { Settings.shared.backedApps }
    private var isStarted = false
    private var isWatching = false

    private static let windowNotifications = [
        kAXMovedNotification,
        kAXResizedNotification,
        kAXUIElementDestroyedNotification,
        kAXWindowMiniaturizedNotification,
        kAXWindowDeminiaturizedNotification,
    ]

    private static let appNotifications = [
        kAXWindowCreatedNotification,
        kAXFocusedWindowChangedNotification,
        kAXMainWindowChangedNotification,
        kAXApplicationActivatedNotification,
        kAXApplicationHiddenNotification,
        kAXApplicationShownNotification,
    ]

    private struct ObservedApp {
        let observer: AXObserver
        let shape: BackingShape
    }

    private var apps: [pid_t: ObservedApp] = [:]
    /// Called on every accessibility notification from a backed app.
    var onActivity: (() -> Void)?
    private var windows: [CGWindowID: TrackedWindow] = [:]
    private var wallpapers: [Wallpaper] = []
    /// Screens whose desktop picture cannot be read; backings show nothing there.
    private(set) var unreadableWallpaperScreens: [String] = []
    var onUnreadableWallpapersChange: (() -> Void)?
    private let wallpaperWatcher = WallpaperWatcher()
    /// While set, the window list reports animated frames, so notifications leave the backings
    /// to the frame loop.
    private var windowManagerActivity: WindowManagerActivity?

    /// False while Halo is off: notifications leave the backings off screen until the frame
    /// loop runs again.
    var isActive = true {
        didSet {
            defer { updateWallpaperWatching() }
            guard !isActive else { return }
            for tracked in windows.values {
                if tracked.backing.isVisible { tracked.backing.orderOut(nil) }
                tracked.isAway = false
                tracked.flight = nil
            }
        }
    }
    /// Desktop pictures are loaded and watched only while a backing can show them.
    private var isWatchingWallpapers = false

    private var refcon: UnsafeMutableRawPointer {
        Unmanaged.passUnretained(self).toOpaque()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        // With the default 6 s, one hung app would stall every other app on the queue.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1)
        watch()
        for app in NSWorkspace.shared.runningApplications {
            attachIfBacked(pid: app.processIdentifier, bundleID: app.bundleIdentifier)
        }
    }

    /// Without Accessibility Halo cannot follow windows, so every backing goes.
    func stop() {
        guard isStarted else { return }
        isStarted = false
        for pid in Array(apps.keys) { detach(pid: pid) }
    }

    private func watch() {
        guard !isWatching else { return }
        isWatching = true
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication
            else { return }
            let pid = app.processIdentifier
            let bundleID = app.bundleIdentifier
            MainActor.assumeIsolated { self?.attachIfBacked(pid: pid, bundleID: bundleID) }
        }
        workspace.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication
            else { return }
            let pid = app.processIdentifier
            MainActor.assumeIsolated { self?.detach(pid: pid) }
        }
        workspace.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reloadWallpapersIfWatching()
                self?.trackAllWindows()
            }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reloadWallpapersIfWatching() }
        }
        wallpaperWatcher.onChange = { [weak self] in self?.reloadWallpapers() }
    }

    /// Window number of each backing on screen, keyed by the window it backs.
    var backingNumbers: [CGWindowID: Int] {
        windows.filter { $0.value.backing.isVisible }.mapValues { $0.backing.windowNumber }
    }

    /// Dims a backing only while its window is undimmed; otherwise the overlay already covers it.
    func updateDim(intensity: Double, undimmedWindows: Set<CGWindowID>) {
        for (id, tracked) in windows {
            tracked.backing.setDim(undimmedWindows.contains(id) ? intensity : 0)
        }
    }

    /// About one display refresh: the time until a changed backing frame reaches the screen.
    private static let predictionLead = 1.0 / 60
    /// A backing trails the window list by about 1.5 refreshes; leading edges keep this far in
    /// at their speed. See docs/macos-behavior.md, "Dragging".
    private static let reversalLag = 1.5 / 60

    /// Brings the backings up to date, or leaves them to WindowManager while it animates.
    func update(_ list: [WindowEntry], windowManagerActivity activity: WindowManagerActivity?) {
        // Hide ahead of Mission Control moving the windows: the list reports a window leaving
        // only once it has, and its backing stands out as undimmed wallpaper meanwhile.
        if activity == .missionControl, windowManagerActivity == nil {
            for tracked in windows.values where !tracked.isAway && tracked.flight == nil {
                if tracked.backing.isVisible { tracked.backing.orderOut(nil) }
                tracked.isAway = true
                tracked.hasLeftForMissionControl = false
            }
        }
        windowManagerActivity = activity
        // Show desktop moves the backings along with their windows itself.
        guard activity != .showingDesktop else { return }
        for tracked in windows.values {
            holdBackWhileAway(tracked, in: list, isWindowManagerDone: activity == nil)
        }
        if activity == nil { verify(list) }
    }

    /// Reorders backings ahead of the rest of the frame: until its backing is there, a window
    /// just come forward shows the one it came forward from through its blur.
    func follow(order ids: [CGWindowID]) {
        guard isActive, windowManagerActivity == nil else { return }
        var didOrder = false
        for tracked in windows.values
        where !tracked.isAway && tracked.flight == nil && tracked.backing.isVisible
            && ids.contains(tracked.windowID)
            && !WindowStack.isImmediatelyBelow(
                CGWindowID(tracked.backing.windowNumber), anchor: tracked.windowID, in: ids)
        {
            tracked.backing.order(.below, relativeTo: Int(tracked.windowID))
            didOrder = true
        }
        if didOrder { CATransaction.flush() }
    }

    /// Places again every backing whose frame, shape or order is off.
    private func verify(_ list: [WindowEntry]) {
        let now = CACurrentMediaTime()
        let ownPID = getpid()
        for tracked in windows.values where !tracked.isAway {
            guard let index = list.firstIndex(where: { $0.id == tracked.windowID }) else {
                if tracked.backing.isVisible { tracked.backing.orderOut(nil) }
                tracked.flight?.leave()
                continue
            }
            // A backing ordered below a full screen app's window lands in front of it.
            if Spaces.showsFullScreenApp(under: list[index].bounds) {
                if tracked.backing.isVisible { tracked.backing.orderOut(nil) }
                continue
            }
            guard !isFlown(tracked, to: list[index].bounds, at: now) else { continue }
            let shape = tracked.backing.shape
            tracked.motion.observe(list[index].bounds, at: now)
            guard
                let placement = tracked.motion.placement(
                    at: now, lead: Self.predictionLead, lag: Self.reversalLag,
                    band: shape.bandWidth, restingInset: shape.restingInset)
            else { continue }
            let bounds = placement.frame
            if !placement.isMoving { tracked.restingFrame = bounds }
            let behind = list[(index + 1)...]
                .filter { $0.layer == 0 && $0.pid != ownPID && $0.alpha > 0 }
                .map(\.bounds)
            let openings =
                placement.isMoving
                ? []
                : EdgeBand.showingWindowsBehind(
                    window: bounds, behind: behind, width: shape.bandWidth
                ).map { local($0, in: bounds) }
            let isInPlace =
                WindowStack.isImmediatelyBelow(
                    CGWindowID(tracked.backing.windowNumber), anchor: tracked.windowID, in: list)
                && tracked.backing.frame == NSScreen.flipped(bounds)
                && tracked.backing.insets == placement.insets
                && tracked.backing.openings == openings
            if !isInPlace {
                let insets = placement.insets
                Log.backing.debug(
                    "place \(tracked.windowID) \(bounds.debugDescription, privacy: .public) insets \(insets.top) \(insets.left) \(insets.bottom) \(insets.right)"
                )
                place(tracked, bounds: bounds, insets: insets, openings: openings)
            }
        }
    }

    /// The backing stays hidden for the whole `Flight` into or out of the Dock. See
    /// docs/macos-behavior.md, "Minimizing into the Dock and back".
    private func isFlown(_ tracked: TrackedWindow, to frame: CGRect, at now: Double) -> Bool {
        // From where it rested: the warp starts too slowly to see from one frame to the next.
        if tracked.flight == nil, let last = tracked.motion.frame,
            case let origin = tracked.restingFrame ?? last,
            SystemAnimation.mayBegin(
                from: origin, last: last, to: frame,
                isMouseDown: NSEvent.pressedMouseButtons != 0,
                isMovedByApp: now - tracked.movedByAppAt < Self.settleTime)
        {
            beginFlight(of: tracked, from: origin, at: now)
        }
        guard tracked.flight != nil else { return false }
        tracked.motion.observe(frame, at: now)
        if tracked.flight?.isOver(listed: frame, lastChange: tracked.motion.changedAt, at: now)
            == true
        {
            Log.backing.debug(
                "landed \(tracked.windowID) \(frame.debugDescription, privacy: .public)")
            tracked.flight = nil
            tracked.motion.settle()
            return false
        }
        if tracked.backing.isVisible { tracked.backing.orderOut(nil) }
        return true
    }

    private func beginFlight(
        of tracked: TrackedWindow, from origin: CGRect, at now: Double, byShortcut: Bool = false
    ) {
        Log.backing.debug(
            "flight \(tracked.windowID) from \(origin.debugDescription, privacy: .public)")
        tracked.flight = Flight(from: origin, at: now, byShortcut: byShortcut)
        if tracked.backing.isVisible { tracked.backing.orderOut(nil) }
    }

    /// Starts a flight for the window in front, or its parent when it is a child window, before
    /// the window list shows the warp. A flight still landing starts over.
    func minimizeShortcutPressed() {
        guard isActive else { return }
        Log.backing.debug("minimize shortcut")
        let ownPID = getpid()
        guard
            let front = WindowEntry.onScreen().first(where: {
                $0.layer == 0 && $0.pid != ownPID && $0.alpha > 0
                    && $0.bounds.width >= WindowStack.minimumSide
                    && $0.bounds.height >= WindowStack.minimumSide
            })
        else { return }
        guard
            let tracked = windows[front.id]
                ?? WindowGroup.members(of: front.id).lazy.compactMap({ self.windows[$0] }).first
        else {
            Log.backing.debug("minimize shortcut: window \(front.id) in front is not backed")
            return
        }
        let origin =
            tracked.flight?.origin ?? tracked.restingFrame ?? tracked.motion.frame ?? front.bounds
        beginFlight(of: tracked, from: origin, at: CACurrentMediaTime(), byShortcut: true)
    }

    /// How long a window must keep still to count as stopped: the window list repeats a frame
    /// now and then while it moves.
    private static let settleTime = 0.1

    /// During Mission Control each backing stays put, hidden while its window is away, until the
    /// window is back or has stopped elsewhere. See docs/macos-behavior.md, "Mission Control,
    /// App Exposé and show desktop".
    private func holdBackWhileAway(
        _ tracked: TrackedWindow, in list: [WindowEntry], isWindowManagerDone: Bool
    ) {
        let backing = tracked.backing
        let frame = list.first { $0.id == tracked.windowID }?.bounds
        let now = CACurrentMediaTime()
        if let frame, NSScreen.flipped(frame) == backing.frame {
            // Hidden ahead of a window that has not started to move yet.
            if tracked.isAway, !isWindowManagerDone, !tracked.hasLeftForMissionControl { return }
            if tracked.isAway {
                tracked.isAway = false
                // At rest, not still on the way in from where it was last seen.
                tracked.motion.observe(frame, at: now)
                tracked.motion.settle()
                backing.order(.below, relativeTo: Int(tracked.windowID))
            }
            return
        }
        if isWindowManagerDone,
            !tracked.isAway || frame == nil
                || now - tracked.motion.changedAt > Self.settleTime
        {
            tracked.isAway = false
            return
        }
        if backing.isVisible { backing.orderOut(nil) }
        tracked.isAway = true
        tracked.hasLeftForMissionControl = true
        if let frame { tracked.motion.observe(frame, at: now) }
    }

    /// Converts a Quartz rectangle to Cocoa coordinates local to `window` (also Quartz).
    private func local(_ rect: CGRect, in window: CGRect) -> CGRect {
        CGRect(
            x: rect.minX - window.minX, y: window.maxY - rect.maxY, width: rect.width,
            height: rect.height)
    }

    // MARK: Apps

    /// Backs the app's windows from now on, or no longer.
    func set(_ bundleID: String, backed: Bool) {
        if backed {
            Settings.shared.backedApps.insert(bundleID)
        } else {
            Settings.shared.backedApps.remove(bundleID)
        }
        guard isStarted else { return }
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) {
            if backed {
                attachIfBacked(pid: app.processIdentifier, bundleID: bundleID)
            } else {
                detach(pid: app.processIdentifier)
            }
        }
    }

    private func attachIfBacked(pid: pid_t, bundleID: String?) {
        guard isStarted, let bundleID, backedApps.contains(bundleID), apps[pid] == nil else {
            return
        }
        let shape = BackingShape.of(bundleID: bundleID)
        var created: AXObserver?
        guard AXObserverCreate(pid, axCallback, &created) == .success, let observer = created else {
            Log.backing.error("could not observe \(bundleID, privacy: .public)")
            return
        }
        apps[pid] = ObservedApp(observer: observer, shape: shape)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        Self.observe(
            Self.appNotifications, of: AXUIElementCreateApplication(pid), with: observer,
            refcon: refcon)
        Log.backing.info("backing \(bundleID, privacy: .public)")
        trackWindows(of: [pid])
    }

    /// Off the main thread, since registering waits for the app to answer; notifications still
    /// arrive on the main run loop, where the observer's source is.
    private static func observe(
        _ notifications: [String], of element: AXUIElement, with observer: AXObserver,
        refcon: UnsafeMutableRawPointer
    ) {
        nonisolated(unsafe) let element = element
        nonisolated(unsafe) let observer = observer
        nonisolated(unsafe) let refcon = refcon
        accessibilityQueue.async {
            for notification in notifications {
                AXObserverAddNotification(observer, element, notification as CFString, refcon)
            }
        }
    }

    private func detach(pid: pid_t) {
        guard let app = apps.removeValue(forKey: pid) else { return }
        // The run loop holds on to the source, which would keep delivering the app's notifications.
        CFRunLoopRemoveSource(
            CFRunLoopGetMain(), AXObserverGetRunLoopSource(app.observer), .defaultMode)
        for (id, tracked) in windows where tracked.pid == pid {
            untrack(id)
        }
    }

    // MARK: Windows

    /// A window an app reported, found off the main thread.
    private struct FoundWindow: @unchecked Sendable {
        let element: AXUIElement
        let windowID: CGWindowID
        let pid: pid_t
    }

    /// Accessibility calls wait for the app to answer, and an app coming forward is busy for a
    /// while; on the main thread that would stall the frame loop.
    private static let accessibilityQueue = DispatchQueue(
        label: "com.niklascarlsen.halo.accessibility", qos: .userInteractive)

    /// Apps list only their windows on the current Space, so this runs again whenever the
    /// Space changes or a backed app comes forward.
    private func trackWindows(of pids: [pid_t]) {
        Self.accessibilityQueue.async { [weak self] in
            let found = pids.flatMap { pid in
                Self.standardWindows(
                    AX.attribute(
                        AXUIElementCreateApplication(pid), kAXWindowsAttribute,
                        as: [AXUIElement].self) ?? [], of: pid)
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.track(found) }
            }
        }
    }

    private func trackAllWindows() {
        trackWindows(of: Array(apps.keys))
    }

    private func trackCreated(_ element: AXUIElement, pid: pid_t) {
        nonisolated(unsafe) let element = element
        Self.accessibilityQueue.async { [weak self] in
            let found = Self.standardWindows([element], of: pid)
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.track(found) }
            }
        }
    }

    private nonisolated static func standardWindows(_ elements: [AXUIElement], of pid: pid_t)
        -> [FoundWindow]
    {
        elements.compactMap { element in
            guard AX.isStandardWindow(element), let windowID = AX.windowID(of: element) else {
                return nil
            }
            return FoundWindow(element: element, windowID: windowID, pid: pid)
        }
    }

    private func track(_ found: [FoundWindow]) {
        for window in found { track(window.element, windowID: window.windowID, pid: window.pid) }
    }

    private func track(_ element: AXUIElement, windowID: CGWindowID, pid: pid_t) {
        guard windows[windowID] == nil, let app = apps[pid] else { return }
        let tracked = TrackedWindow(
            element: element, windowID: windowID, pid: pid,
            backing: BackingWindow(shape: app.shape))
        windows[windowID] = tracked
        updateWallpaperWatching()
        tracked.backing.show(wallpapers)
        Self.observe(Self.windowNotifications, of: element, with: app.observer, refcon: refcon)
        sync(tracked)
    }

    private func untrack(_ windowID: CGWindowID) {
        windows.removeValue(forKey: windowID)?.backing.orderOut(nil)
        updateWallpaperWatching()
    }

    fileprivate func handle(_ notification: String, element: AXUIElement) {
        Log.backing.debug("\(notification, privacy: .public)")
        defer { onActivity?() }
        switch notification {
        case kAXWindowCreatedNotification:
            var pid: pid_t = 0
            AXUIElementGetPid(element, &pid)
            trackCreated(element, pid: pid)
        case kAXUIElementDestroyedNotification:
            if let id = windows.first(where: { CFEqual($0.value.element, element) })?.key {
                untrack(id)
            }
        case kAXMovedNotification, kAXResizedNotification:
            // A flight into the Dock never reports a move, so one that seemed to begin was the
            // app's own change, reported after the window list showed it.
            guard let tracked = windows.values.first(where: { CFEqual($0.element, element) })
            else { break }
            tracked.movedByAppAt = CACurrentMediaTime()
            if tracked.flight != nil {
                Log.backing.debug("no flight \(tracked.windowID): moved by the app")
                tracked.flight = nil
            }
        case kAXWindowMiniaturizedNotification, kAXWindowDeminiaturizedNotification:
            if let tracked = windows.values.first(where: { CFEqual($0.element, element) }) {
                sync(tracked)
            }
        default:
            // Activation, focus and hiding change the order of every backed window, and an
            // app brought forward from another Space now lists the windows it has here.
            trackAllWindows()
            for tracked in windows.values { sync(tracked) }
        }
    }

    /// Places the backing under its window, or hides it while the window is off or full screen.
    private func sync(_ tracked: TrackedWindow) {
        guard isActive, windowManagerActivity == nil, !tracked.isAway, tracked.flight == nil
        else {
            return
        }
        guard let entry = WindowEntry.onScreen(tracked.windowID),
            !Spaces.showsFullScreenApp(under: entry.bounds)
        else {
            tracked.backing.orderOut(nil)
            return
        }
        // Keeps the shape; the frame loop brings it up to date on its next run.
        place(
            tracked, bounds: entry.bounds, insets: tracked.backing.insets,
            openings: tracked.backing.openings)
    }

    /// `bounds` is in Quartz coordinates, as the window list reports it.
    private func place(
        _ tracked: TrackedWindow, bounds: CGRect, insets: EdgeInsets, openings: [CGRect]
    ) {
        tracked.backing.update(
            frame: NSScreen.flipped(bounds), insets: insets, openings: openings)
        tracked.backing.order(.below, relativeTo: Int(tracked.windowID))
    }

    private func updateWallpaperWatching() {
        let needed = isActive && !windows.isEmpty
        guard needed != isWatchingWallpapers else { return }
        isWatchingWallpapers = needed
        if needed {
            wallpaperWatcher.start()
            reloadWallpapers()
        } else {
            wallpaperWatcher.stop()
            wallpapers = []
            // Hidden backings would otherwise keep the decoded pictures in memory.
            for tracked in windows.values { tracked.backing.show([]) }
            setUnreadableWallpaperScreens([])
        }
    }

    private func reloadWallpapersIfWatching() {
        if isWatchingWallpapers { reloadWallpapers() }
    }

    private func reloadWallpapers() {
        let current = Wallpaper.current()
        wallpapers = current.wallpapers
        setUnreadableWallpaperScreens(current.unreadableScreens)
        for tracked in windows.values { tracked.backing.show(wallpapers) }
    }

    private func setUnreadableWallpaperScreens(_ screens: [String]) {
        guard screens != unreadableWallpaperScreens else { return }
        unreadableWallpaperScreens = screens
        onUnreadableWallpapersChange?()
    }
}

/// AX observers deliver on the run loop they were added to: the main one.
private func axCallback(
    _: AXObserver, _ element: AXUIElement, _ notification: CFString,
    _ refcon: UnsafeMutableRawPointer?
) {
    guard let refcon else { return }
    let name = notification as String
    // Already on the main thread, so nothing actually crosses an isolation boundary.
    let tracker = Unmanaged<BackingTracker>.fromOpaque(refcon)
    nonisolated(unsafe) let element = element
    MainActor.assumeIsolated {
        tracker.takeUnretainedValue().handle(name, element: element)
    }
}
