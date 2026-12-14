import AppKit
import HaloCore

/// Sits below a translucent window and shows the desktop picture behind it instead of windows.
final class BackingWindow: OverlayWindow {
    let shape: BackingShape
    /// Holds the wallpaper inside the target's outline, `insets` from its edges.
    private let clipLayer = CALayer()
    /// Cuts the parts of the edge band that show the windows behind out of `clipLayer`.
    private let bandMask = CAShapeLayer()
    private(set) var insets: EdgeInsets
    /// Window-local Cocoa rectangles where the windows behind show through.
    private(set) var openings: [CGRect] = []
    private var wallpaperLayers: [(layer: CALayer, wallpaper: Wallpaper)] = []
    /// Fully dimmed this far in along the sides, then fading out over about twice `edgeFade`.
    private static let edgeSolid: CGFloat = 6
    /// Dims further in at the corners, where the edge glow is strongest.
    private static let holeCornerRadius: CGFloat = 40
    private static let edgeFade: CGFloat = 6
    /// Dims only the edge, as the inner shadow of the clip, where the window's corners and edge
    /// highlight would otherwise glow against the dimmed surroundings.
    private let dimLayer = CAShapeLayer()

    init(shape: BackingShape) {
        self.shape = shape
        insets = EdgeInsets(all: shape.restingInset)
        super.init(frame: .zero, collectionBehavior: .transient)
        let view = NSView()
        view.wantsLayer = true
        clipLayer.cornerCurve = .circular
        clipLayer.masksToBounds = true
        clipLayer.actions = ["position": NSNull(), "bounds": NSNull(), "cornerRadius": NSNull()]
        bandMask.actions = ["path": NSNull(), "position": NSNull(), "bounds": NSNull()]
        dimLayer.fillColor = NSColor.black.cgColor
        dimLayer.shadowColor = NSColor.black.cgColor
        dimLayer.shadowOpacity = 1
        dimLayer.shadowRadius = Self.edgeFade
        dimLayer.shadowOffset = .zero
        dimLayer.opacity = 0
        dimLayer.actions = [
            "opacity": NSNull(), "position": NSNull(), "bounds": NSNull(), "path": NSNull(),
            "shadowPath": NSNull(),
        ]
        clipLayer.addSublayer(dimLayer)
        view.layer?.addSublayer(clipLayer)
        contentView = view
    }

    /// One layer per screen in global coordinates, so moving only shifts the layers. With no
    /// readable wallpaper the backing stays clear: black would make the window look opaque.
    func show(_ wallpapers: [Wallpaper]) {
        for (layer, _) in wallpaperLayers { layer.removeFromSuperlayer() }
        wallpaperLayers = wallpapers.map { wallpaper in
            let layer = CALayer()
            layer.contents = wallpaper.image
            layer.contentsGravity = wallpaper.contentsGravity
            layer.backgroundColor = wallpaper.fillColor
            layer.masksToBounds = true
            layer.actions = ["position": NSNull(), "bounds": NSNull(), "frame": NSNull()]
            clipLayer.insertSublayer(layer, below: dimLayer)
            return (layer, wallpaper)
        }
        layoutLayers()
    }

    func setDim(_ intensity: Double) {
        guard dimLayer.opacity != Float(intensity) else { return }
        dimLayer.opacity = Float(intensity)
    }

    /// `newFrame` is in Cocoa coordinates, `openings` window-local.
    func update(
        frame newFrame: CGRect, insets newInsets: EdgeInsets, openings newOpenings: [CGRect]
    ) {
        guard newFrame != frame || newInsets != insets || newOpenings != openings else { return }
        insets = newInsets
        openings = newOpenings
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        setFrame(newFrame, display: true)
        layoutLayers()
        CATransaction.commit()
    }

    private func layoutLayers() {
        clipLayer.frame = insets.inset(cocoa: CGRect(origin: .zero, size: frame.size))
        // Concentric with the target's corners, and circular like them.
        clipLayer.cornerRadius = max(
            shape.cornerRadius - min(insets.top, insets.left, insets.bottom, insets.right), 0)
        if openings.isEmpty {
            clipLayer.mask = nil
        } else {
            let clip = clipLayer.bounds
            let cutouts = CGMutablePath()
            for opening in openings {
                cutouts.addRect(opening.offsetBy(dx: -insets.left, dy: -insets.bottom))
            }
            bandMask.frame = clip
            bandMask.path = CGPath(rect: clip, transform: nil).subtracting(cutouts)
            clipLayer.mask = bandMask
        }
        for (layer, wallpaper) in wallpaperLayers {
            layer.frame = wallpaper.screenFrame.offsetBy(
                dx: -frame.minX - insets.left, dy: -frame.minY - insets.bottom)
        }
        let clip = CGRect(origin: .zero, size: clipLayer.bounds.size)
        dimLayer.frame = clip
        // A real hole, not an even-odd one: shadow paths fill with the nonzero rule.
        var ring = CGPath(
            rect: clip.insetBy(dx: -4 * Self.edgeFade, dy: -4 * Self.edgeFade), transform: nil)
        let hole = clip.insetBy(dx: Self.edgeSolid, dy: Self.edgeSolid)
        let holeRadius = Self.holeCornerRadius
        if hole.width > 2 * holeRadius, hole.height > 2 * holeRadius {
            ring = ring.subtracting(
                CGPath(
                    roundedRect: hole, cornerWidth: holeRadius, cornerHeight: holeRadius,
                    transform: nil))
        }
        dimLayer.path = ring
        dimLayer.shadowPath = ring
    }
}
