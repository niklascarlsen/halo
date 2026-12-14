import CoreGraphics
import Foundation

/// What WindowManager is doing with the windows, told by its own windows in the list.
public enum WindowManagerActivity: Equatable, Sendable {
    /// "Click wallpaper to show desktop".
    case showingDesktop
    /// Mission Control or App Exposé.
    case missionControl

    /// Layer of the `ShowDesktopOverlay` window.
    public static let showDesktopOverlayLayer = 18
    /// Layer of the `ExposeShieldWindow`, up only once the fingers let go with the trackpad gesture.
    public static let exposeShieldLayer = 19
    /// Layer of the Spaces bar, up from the gesture's first frame until the windows are back.
    public static let spacesBarLayer = 14

    public static func current(in list: [WindowEntry], windowManagerPID: pid_t) -> Self? {
        let layers = Set(list.lazy.filter { $0.pid == windowManagerPID }.map(\.layer))
        if layers.contains(showDesktopOverlayLayer) { return .showingDesktop }
        if layers.contains(exposeShieldLayer) || layers.contains(spacesBarLayer) {
            return .missionControl
        }
        return nil
    }
}
