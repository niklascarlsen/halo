import CoreGraphics
import Foundation

/// A window below the dim overlay that stays undimmed: the overlay leaves its visible part open.
public struct DimCutout: Equatable, Sendable {
    /// A window's outline, in Quartz coordinates.
    public struct Outline: Equatable, Sendable {
        public let bounds: CGRect
        public let cornerRadius: CGFloat

        public init(bounds: CGRect, cornerRadius: CGFloat) {
            self.bounds = bounds
            self.cornerRadius = cornerRadius
        }

        fileprivate var path: CGPath {
            CGPath(
                roundedRect: bounds, cornerWidth: cornerRadius, cornerHeight: cornerRadius,
                transform: nil)
        }
    }

    public let windowID: CGWindowID
    public let outline: Outline
    /// Windows above it but below the overlay; they stay dimmed where they lie over it.
    public let coveredBy: [Outline]

    public init(windowID: CGWindowID, outline: Outline, coveredBy: [Outline]) {
        self.windowID = windowID
        self.outline = outline
        self.coveredBy = coveredBy
    }

    /// A window above the overlay needs no cutout.
    public static func all(
        on screen: CGRect, in list: [WindowEntry], firstBelowOverlay: Int,
        undimmedPIDs: Set<pid_t>, ignoring ownPID: pid_t, cornerRadius: CGFloat
    ) -> [DimCutout] {
        var cutouts: [DimCutout] = []
        var above: [Outline] = []
        for entry in windowsBelowOverlay(
            on: screen, in: list, from: firstBelowOverlay, ignoring: ownPID)
        {
            let outline = Outline(bounds: entry.bounds, cornerRadius: cornerRadius)
            if undimmedPIDs.contains(entry.pid) {
                cutouts.append(DimCutout(windowID: entry.id, outline: outline, coveredBy: above))
            }
            above.append(outline)
        }
        return cutouts
    }

    /// All the overlay dims when the desktop between windows stays undimmed.
    public static func outlinesBelowOverlay(
        on screen: CGRect, in list: [WindowEntry], firstBelowOverlay: Int,
        ignoring ownPID: pid_t, cornerRadius: CGFloat
    ) -> [Outline] {
        windowsBelowOverlay(on: screen, in: list, from: firstBelowOverlay, ignoring: ownPID).map {
            Outline(bounds: $0.bounds, cornerRadius: cornerRadius)
        }
    }

    private static func windowsBelowOverlay(
        on screen: CGRect, in list: [WindowEntry], from index: Int, ignoring ownPID: pid_t
    ) -> [WindowEntry] {
        list[index...].filter {
            $0.pid != ownPID && WindowStack.isNormal($0) && $0.bounds.intersects(screen)
        }
    }

    /// In the layer's coordinates (y up). Cutouts never overlap: each leaves out the windows
    /// above it.
    public static func dimmedArea(
        of screen: CGRect, onlyOver windows: [Outline]? = nil, leaving cutouts: [DimCutout]
    ) -> CGPath {
        // Quartz (y down) to layer coordinates (y up).
        var toLocal = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -screen.minX, ty: screen.maxY)
        let dimmed: CGPath
        if let windows {
            let union = CGMutablePath()
            for outline in windows { union.addPath(outline.path) }
            dimmed = union.copy(using: &toLocal) ?? union
        } else {
            dimmed = CGPath(rect: CGRect(origin: .zero, size: screen.size), transform: nil)
        }
        guard !cutouts.isEmpty else { return dimmed }
        let open = CGMutablePath()
        for cutout in cutouts {
            let above = CGMutablePath()
            for outline in cutout.coveredBy { above.addPath(outline.path) }
            open.addPath(cutout.outline.path.subtracting(above))
        }
        return dimmed.subtracting(open.copy(using: &toLocal) ?? open)
    }
}
