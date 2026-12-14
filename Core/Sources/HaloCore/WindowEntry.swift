import CoreGraphics
import Foundation

/// One on-screen window from the window server's list.
public struct WindowEntry: Equatable, Sendable {
    public let id: CGWindowID
    public let pid: pid_t
    public let layer: Int
    public let alpha: Double
    /// In Quartz coordinates.
    public let bounds: CGRect

    public init(id: CGWindowID, pid: pid_t, layer: Int = 0, alpha: Double = 1, bounds: CGRect) {
        self.id = id
        self.pid = pid
        self.layer = layer
        self.alpha = alpha
        self.bounds = bounds
    }

    /// Reads one dictionary from `CGWindowListCopyWindowInfo`.
    public init?(info: [String: Any]) {
        guard let id = info[kCGWindowNumber as String] as? CGWindowID,
            let pid = info[kCGWindowOwnerPID as String] as? pid_t,
            let boundsInfo = info[kCGWindowBounds as String] as? NSDictionary,
            let bounds = CGRect(dictionaryRepresentation: boundsInfo)
        else { return nil }
        self.init(
            id: id, pid: pid, layer: info[kCGWindowLayer as String] as? Int ?? 0,
            alpha: info[kCGWindowAlpha as String] as? Double ?? 1, bounds: bounds)
    }
}
