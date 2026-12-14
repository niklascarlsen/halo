import CoreGraphics

/// A window flying into or out of the Dock, while its backing stays hidden. See
/// docs/macos-behavior.md, "Minimizing into the Dock and back".
public struct Flight: Equatable, Sendable {
    /// How long the warp still draws a window after the window list shows it landed.
    public static let landingTime = 0.2
    /// How long a window must keep still away from `origin` to be at rest; the window list
    /// repeats frames mid-flight.
    public static let settleTime = 0.1
    /// How long a flight begun by the minimize shortcut waits for the window to leave.
    public static let shortcutWait = 1.0

    /// Where the window rested before.
    public let origin: CGRect
    private let beganAt: Double
    /// Whether the window was listed away from `origin`, or not at all, since.
    private var hasLeft: Bool
    private var landedAt: Double?

    public init(from origin: CGRect, at time: Double, byShortcut: Bool = false) {
        self.origin = origin
        beganAt = time
        hasLeft = !byShortcut
    }

    /// The window is not listed: it is in the Dock.
    public mutating func leave() {
        hasLeft = true
        landedAt = nil
    }

    /// True once the window is back at `origin` and the warp is done, or at rest elsewhere. A
    /// shortcut flight whose window never left was none.
    public mutating func isOver(listed frame: CGRect, lastChange: Double, at now: Double) -> Bool {
        let isAtOrigin = SystemAnimation.hasLanded(frame, at: origin)
        guard hasLeft || !isAtOrigin else {
            return now - beganAt > Self.shortcutWait
        }
        guard isAtOrigin else {
            hasLeft = true
            landedAt = nil
            return now - lastChange > Self.settleTime
        }
        let landed = landedAt ?? now
        landedAt = landed
        return now - landed >= Self.landingTime
    }
}
