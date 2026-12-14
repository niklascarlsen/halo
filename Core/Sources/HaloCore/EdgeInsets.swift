import CoreGraphics

/// Insets named as the sides appear on screen.
public struct EdgeInsets: Equatable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat

    public init(top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    public init(all inset: CGFloat) {
        self.init(top: inset, left: inset, bottom: inset, right: inset)
    }

    /// `rect` is in Cocoa coordinates (y up).
    public func inset(cocoa rect: CGRect) -> CGRect {
        CGRect(
            x: rect.minX + left, y: rect.minY + bottom,
            width: max(rect.width - left - right, 0), height: max(rect.height - top - bottom, 0))
    }
}
