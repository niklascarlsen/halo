import CoreGraphics

/// The outline of a backed app's windows, and how the backing fits inside it.
struct BackingShape {
    let cornerRadius: CGFloat
    /// Keeps the backing's antialiased outline from meeting the window's own.
    let restingInset: CGFloat
    /// How far in the edge highlight of a translucent window reaches. See
    /// docs/macos-behavior.md, "Translucent windows and their edges".
    let bandWidth: CGFloat

    /// Measured on macOS 27 for WezTerm with `window_decorations = "RESIZE"`.
    static let wezTerm = BackingShape(cornerRadius: 11, restingInset: 1, bandWidth: 16)

    /// Measured on macOS 27 for a document window with a toolbar. Fits apps not measured: on
    /// their slightly tighter corners the backing stops inside the edge band.
    static let standard = BackingShape(cornerRadius: 16, restingInset: 1, bandWidth: 16)

    static func of(bundleID: String) -> BackingShape {
        bundleID == "com.github.wez.wezterm" ? .wezTerm : .standard
    }
}
