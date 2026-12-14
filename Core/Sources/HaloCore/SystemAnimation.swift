import CoreGraphics

/// Tells from a window's listed frames when the Dock flies it in or out. See
/// docs/macos-behavior.md, "Minimizing into the Dock and back".
public enum SystemAnimation {
    /// The window list and the warp round differently.
    public static let tolerance: CGFloat = 2

    /// A resize moving opposite edges (no drag or user resize does), or leaving `rest` with no
    /// mouse button down. Never when the app reported a move or resize, as it does for its own
    /// and Rectangle's but not for a flight.
    public static func mayBegin(
        from rest: CGRect, last: CGRect, to new: CGRect, isMouseDown: Bool, isMovedByApp: Bool
    ) -> Bool {
        let moved = { (a: CGFloat, b: CGFloat) in abs(a - b) > tolerance }
        let isResized = moved(rest.width, new.width) || moved(rest.height, new.height)
        let movesBothSides =
            (moved(rest.minX, new.minX) && moved(rest.maxX, new.maxX))
            || (moved(rest.minY, new.minY) && moved(rest.maxY, new.maxY))
        guard !isMovedByApp else { return false }
        if isResized && movesBothSides { return true }
        // Only from rest: the window list reports a drag's last frames after the mouse is up.
        let isAway = { (frame: CGRect) in
            moved(rest.minX, frame.minX) || moved(rest.maxX, frame.maxX)
                || moved(rest.minY, frame.minY) || moved(rest.maxY, frame.maxY)
        }
        return !isAway(last) && isAway(new) && !isMouseDown
    }

    /// Exact, not within `tolerance`: the warp passes close by a frame or two before landing.
    public static func hasLanded(_ frame: CGRect, at origin: CGRect) -> Bool {
        frame.integral == origin.integral
    }
}
