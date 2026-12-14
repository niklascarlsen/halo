import AppKit
import HaloCore

/// Covers one screen with translucent black, leaving its cutouts open.
final class DimWindow: OverlayWindow {
    private let screenBounds: CGRect
    private let dimLayer = CAShapeLayer()
    private var cutouts: [DimCutout] = []
    private var windows: [DimCutout.Outline]?

    init(screen: NSScreen) {
        screenBounds = NSScreen.flipped(screen.frame)
        super.init(
            frame: screen.frame,
            collectionBehavior: [.canJoinAllSpaces, .stationary])
        setFrame(screen.frame, display: false)
        let view = NSView()
        view.wantsLayer = true
        dimLayer.frame = CGRect(origin: .zero, size: screen.frame.size)
        dimLayer.fillColor = NSColor.black.cgColor
        dimLayer.actions = ["opacity": NSNull(), "path": NSNull()]
        dimLayer.path = DimCutout.dimmedArea(of: screenBounds, leaving: [])
        view.layer?.addSublayer(dimLayer)
        contentView = view
    }

    func apply(intensity: Double) {
        dimLayer.opacity = Float(intensity)
    }

    /// Flushes at once, so a window losing focus has its cutout before the overlay goes over it.
    /// `onlyOver` is nil to dim the whole screen.
    func leaveOpen(_ newCutouts: [DimCutout], onlyOver newWindows: [DimCutout.Outline]? = nil) {
        guard newCutouts != cutouts || newWindows != windows else { return }
        cutouts = newCutouts
        windows = newWindows
        dimLayer.path = DimCutout.dimmedArea(
            of: screenBounds, onlyOver: newWindows, leaving: newCutouts)
        CATransaction.flush()
    }
}
