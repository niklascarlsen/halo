import AppKit
import HaloCore

/// One `DimWindow` per screen, kept directly below that screen's topmost window (or its backing).
@MainActor
final class Dimmer {
    private struct Overlay {
        let screenFrame: CGRect
        let display: DisplayUUID?
        let window: DimWindow
    }

    /// A cutout rounder than its window dims a sliver of the corner; a squarer one lets the
    /// undimmed backdrop glow around it.
    private static let windowCornerRadius: CGFloat = 16

    /// WindowManager is done a few frames before the windows have landed.
    private static let landingTime = 0.25
    private var lastAnimationAt = -Double.infinity

    /// Asked once per top window, as the question waits for the window server. A child window
    /// added later goes above its parent and becomes the new top window.
    private var topGroups: [CGWindowID: Set<CGWindowID>] = [:]

    private var overlays: [Overlay] = []

    let undimmedApps = UndimmedApps()

    var onIntensityChange: (() -> Void)?

    var intensity: Double {
        get { Settings.shared.dimIntensity }
        set {
            Settings.shared.dimIntensity = newValue
            applyIntensity()
            onIntensityChange?()
        }
    }

    var dimsDesktop: Bool {
        get { Settings.shared.dimsDesktop }
        set { Settings.shared.dimsDesktop = newValue }
    }

    func adjust(bySteps steps: Int) {
        intensity = DimLevel.adjusted(intensity, bySteps: steps)
    }

    func start() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuildOverlays() }
        }
        undimmedApps.start()
        rebuildOverlays()
    }

    /// Returns the windows left undimmed. When the frontmost app other than Halo has no window
    /// on screen, nothing has focus and the top windows are dimmed too. While WindowManager
    /// animates, the overlay goes whole below the lowest undimmed window instead of cutting out
    /// (docs/macos-behavior.md, "Mission Control, App Exposé and show desktop").
    func update(
        _ list: [WindowEntry], backingNumbers: [CGWindowID: Int],
        focusedPID: pid_t?, isWindowManagerAnimating: Bool
    ) -> Set<CGWindowID> {
        let ownPID = getpid()
        let now = CACurrentMediaTime()
        if isWindowManagerAnimating { lastAnimationAt = now }
        let isAnimating = now - lastAnimationAt < Self.landingTime
        let isFocusOnDesktop = focusedPID.map {
            $0 != ownPID && !WindowStack.hasNormalWindow(of: $0, in: list)
        }
        var undimmed: Set<CGWindowID> = []
        var groups: [CGWindowID: Set<CGWindowID>] = [:]
        defer { topGroups = groups }
        for overlay in overlays {
            let isFullScreen = overlay.display.map(Spaces.showsFullScreenApp) ?? false
            let screen = NSScreen.flipped(overlay.screenFrame)
            guard !isFullScreen,
                let top = WindowStack.topmost(on: screen, in: list, ignoring: ownPID)
            else {
                if overlay.window.isVisible { overlay.window.orderOut(nil) }
                continue
            }
            let overlayID = CGWindowID(overlay.window.windowNumber)
            let isNothingFocused = isFocusOnDesktop ?? false
            let topIndex = list.firstIndex(of: top) ?? 0
            // The window server orders the top window and its child windows as one.
            let group = topGroups[top.id] ?? WindowGroup.members(of: top.id)
            groups[top.id] = group
            let groupEnd = WindowStack.lowestIndex(of: group, from: topIndex, in: list)
            let focused = list[topIndex...groupEnd].filter { group.contains($0.id) }.map(\.id)
            if isAnimating,
                let lowest = WindowStack.lowest(
                    of: undimmedApps.pids, on: screen, in: list,
                    after: isNothingFocused ? topIndex - 1 : groupEnd)
            {
                undimmed.formUnion(focused)
                undimmed.formUnion(
                    list[topIndex...].filter { undimmedApps.pids.contains($0.pid) }.map(\.id))
                let anchor = backingNumbers[lowest.id].map { CGWindowID($0) } ?? lowest.id
                if !WindowStack.isBelow(overlayID, anchor: anchor, in: list, onlyPassing: ownPID) {
                    overlay.window.order(.below, relativeTo: Int(anchor))
                }
                // Only once the windows are above it, or they would show dimmed for a frame.
                overlay.window.leaveOpen([], onlyOver: dimsDesktop ? nil : [])
                continue
            }
            let firstBelowOverlay = isNothingFocused ? topIndex : groupEnd + 1
            let cutouts = DimCutout.all(
                on: screen, in: list, firstBelowOverlay: firstBelowOverlay,
                undimmedPIDs: undimmedApps.pids, ignoring: ownPID,
                cornerRadius: Self.windowCornerRadius)
            let dimmedWindows =
                dimsDesktop
                ? nil
                : DimCutout.outlinesBelowOverlay(
                    on: screen, in: list, firstBelowOverlay: firstBelowOverlay,
                    ignoring: ownPID, cornerRadius: Self.windowCornerRadius)
            overlay.window.leaveOpen(cutouts, onlyOver: dimmedWindows)
            undimmed.formUnion(cutouts.map(\.windowID))
            if isNothingFocused {
                if !WindowStack.isAbove(overlayID, anchor: top.id, in: list, onlyPassing: ownPID) {
                    Log.dimming.debug("no focused window, dimming above window \(top.id)")
                    overlay.window.order(.above, relativeTo: Int(top.id))
                }
                continue
            }
            undimmed.formUnion(focused)
            let lowestFocused = list[groupEnd].id
            let anchor = backingNumbers[lowestFocused].map { CGWindowID($0) } ?? lowestFocused
            if !WindowStack.isBelow(overlayID, anchor: anchor, in: list, onlyPassing: ownPID) {
                Log.dimming.debug("dimming below window \(lowestFocused)")
                overlay.window.order(.below, relativeTo: Int(anchor))
            }
        }
        return undimmed
    }

    func hide() {
        for overlay in overlays where overlay.window.isVisible { overlay.window.orderOut(nil) }
    }

    private func rebuildOverlays() {
        for overlay in overlays { overlay.window.orderOut(nil) }
        overlays = NSScreen.screens.map {
            Overlay(screenFrame: $0.frame, display: DisplayUUID($0), window: DimWindow(screen: $0))
        }
        applyIntensity()
    }

    private func applyIntensity() {
        for overlay in overlays { overlay.window.apply(intensity: intensity) }
    }
}
