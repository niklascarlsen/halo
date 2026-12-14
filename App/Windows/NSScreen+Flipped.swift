import AppKit
import HaloCore

extension NSScreen {
    /// Converts between Quartz and Cocoa coordinates, in either direction.
    static func flipped(_ rect: CGRect) -> CGRect {
        Geometry.flipped(rect, primaryScreenHeight: screens.first?.frame.height ?? 0)
    }
}
