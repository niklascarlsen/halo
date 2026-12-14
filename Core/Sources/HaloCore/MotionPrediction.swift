import CoreGraphics

/// Predicts where a window will be when Halo's next change shows, so its backing does not
/// trail behind. See docs/macos-behavior.md, "Dragging".
public struct MotionPrediction: Equatable, Sendable {
    /// How long a window must keep still to count as resting; the window list repeats frames
    /// mid-move.
    public static let restDelay = 0.05

    /// Where a backing goes and how far its content keeps inside the window's edges.
    public struct Placement: Equatable, Sendable {
        /// Quartz coordinates, like the window list.
        public let frame: CGRect
        public let insets: EdgeInsets
        public let isMoving: Bool
    }

    public private(set) var frame: CGRect?
    /// When `frame` was first seen; never while it is known to rest.
    public private(set) var changedAt = -Double.infinity
    private var lastLook = -Double.infinity
    /// Timed from when the frame before was first seen, so repeated frames are no stop.
    private var movedFrom: CGRect?
    private var moveDuration = 0.0

    public init() {}

    public mutating func observe(_ newFrame: CGRect, at time: Double) {
        defer { lastLook = time }
        guard let frame else {
            self.frame = newFrame
            return
        }
        guard newFrame != frame else { return }
        // A window that rested began to move somewhere since the last look.
        let start = isMoving(at: lastLook) ? changedAt : lastLook
        movedFrom = frame
        moveDuration = time - start
        self.frame = newFrame
        changedAt = time
    }

    /// Takes the window to be resting where it is now, without waiting for `restDelay`.
    public mutating func settle() {
        changedAt = -.infinity
        movedFrom = nil
    }

    public func isMoving(at time: Double) -> Bool {
        time - changedAt < Self.restDelay
    }

    /// Moving, each edge goes on at its speed for `lead` seconds. An outward edge leads at most
    /// `band` and its content keeps a further `lag` seconds of travel in, so a stop or turn
    /// never puts it outside the window; an inward edge leads twice as far, which only widens
    /// the band.
    public func placement(
        at time: Double, lead: Double, lag: Double, band: CGFloat, restingInset: CGFloat
    ) -> Placement? {
        guard let frame else { return nil }
        guard isMoving(at: time) else {
            return Placement(frame: frame, insets: EdgeInsets(all: restingInset), isMoving: false)
        }
        let movedFrom = movedFrom ?? frame
        let duration = max(moveDuration, 0.001)
        /// `outward` is the direction in which the edge leaves the window: -1 or 1.
        func edge(_ now: CGFloat, _ before: CGFloat, outward: CGFloat) -> (
            position: CGFloat, inset: CGFloat
        ) {
            let speed = (now - before) / duration
            let step = speed * lead
            guard speed * outward > 0 else { return (now + 2 * step, band) }
            return (now + min(max(step, -band), band), band + (abs(speed) * lag).rounded())
        }
        let left = edge(frame.minX, movedFrom.minX, outward: -1)
        let top = edge(frame.minY, movedFrom.minY, outward: -1)
        let right = edge(frame.maxX, movedFrom.maxX, outward: 1)
        let bottom = edge(frame.maxY, movedFrom.maxY, outward: 1)
        return Placement(
            frame: CGRect(
                x: left.position, y: top.position, width: max(right.position - left.position, 0),
                height: max(bottom.position - top.position, 0)),
            insets: EdgeInsets(
                top: top.inset, left: left.inset, bottom: bottom.inset, right: right.inset),
            isMoving: true)
    }
}
