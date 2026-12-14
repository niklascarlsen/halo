import ApplicationServices
import HaloCore

/// A window of a backed app and the backing kept below it.
@MainActor
final class TrackedWindow {
    let element: AXUIElement
    let windowID: CGWindowID
    let pid: pid_t
    let backing: BackingWindow
    var motion = MotionPrediction()
    /// True while Mission Control has the window away; its backing is hidden meanwhile.
    var isAway = false
    /// False while the backing is hidden ahead of a window Mission Control has yet to move.
    var hasLeftForMissionControl = false
    /// Set while the window flies into the Dock or out of it; its backing is hidden meanwhile.
    var flight: Flight?
    var restingFrame: CGRect?
    /// When the app last reported that it moved or resized the window.
    var movedByAppAt = -Double.infinity

    init(element: AXUIElement, windowID: CGWindowID, pid: pid_t, backing: BackingWindow) {
        self.element = element
        self.windowID = windowID
        self.pid = pid
        self.backing = backing
    }
}
