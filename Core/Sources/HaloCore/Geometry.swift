import CoreGraphics

public enum Geometry {
    /// Between Quartz (top-left origin on the primary screen) and Cocoa (bottom-left); it is
    /// its own inverse.
    public static func flipped(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width,
            height: rect.height)
    }
}
