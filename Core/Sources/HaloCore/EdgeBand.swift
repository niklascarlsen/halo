import CoreGraphics

/// Where the backing holds back along a window's edge, so the edge highlight matches what lies
/// just outside. See docs/macos-behavior.md, "Translucent windows and their edges".
public enum EdgeBand {
    /// The parts of the band under which a window from `behind` (front to back) shows that
    /// also shows, uncovered, the whole `width` outside.
    public static func showingWindowsBehind(window: CGRect, behind: [CGRect], width: CGFloat)
        -> [CGRect]
    {
        let w = width
        // The top and bottom outside strips reach around the corners.
        let sides: [(outside: CGRect, inside: CGRect, horizontal: Bool)] = [
            (
                CGRect(
                    x: window.minX - w, y: window.minY - w, width: window.width + 2 * w, height: w),
                CGRect(x: window.minX, y: window.minY, width: window.width, height: w), true
            ),
            (
                CGRect(x: window.minX - w, y: window.maxY, width: window.width + 2 * w, height: w),
                CGRect(x: window.minX, y: window.maxY - w, width: window.width, height: w), true
            ),
            (
                CGRect(x: window.minX - w, y: window.minY, width: w, height: window.height),
                CGRect(x: window.minX, y: window.minY, width: w, height: window.height), false
            ),
            (
                CGRect(x: window.maxX, y: window.minY, width: w, height: window.height),
                CGRect(x: window.maxX - w, y: window.minY, width: w, height: window.height), false
            ),
        ]
        var regions: [CGRect] = []
        for (index, other) in behind.enumerated() {
            let inFront = behind[..<index]
            for side in sides {
                // A window sticking out less than the band (two windows tiled almost alike)
                // would show as a dark strip.
                for outside in visible(other.intersection(side.outside), past: inFront)
                where (side.horizontal ? outside.height : outside.width) >= w {
                    // So a corner the window behind wraps around clears too.
                    let reach =
                        side.horizontal
                        ? CGRect(
                            x: outside.minX - w, y: side.inside.minY,
                            width: outside.width + 2 * w, height: w)
                        : CGRect(
                            x: side.inside.minX, y: outside.minY - w, width: w,
                            height: outside.height + 2 * w)
                    let under = side.inside.intersection(other).intersection(reach)
                    regions += visible(under, past: inFront)
                }
            }
        }
        return regions
    }

    private static func visible(_ rect: CGRect, past covers: ArraySlice<CGRect>) -> [CGRect] {
        guard !rect.isNull, !rect.isEmpty else { return [] }
        var parts = [rect]
        for cover in covers {
            parts = parts.flatMap { subtract(cover, from: $0) }
            if parts.isEmpty { break }
        }
        return parts
    }

    private static func subtract(_ cover: CGRect, from rect: CGRect) -> [CGRect] {
        let overlap = rect.intersection(cover)
        guard !overlap.isNull, !overlap.isEmpty else { return [rect] }
        return [
            CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: overlap.minY - rect.minY),
            CGRect(
                x: rect.minX, y: overlap.maxY, width: rect.width, height: rect.maxY - overlap.maxY),
            CGRect(
                x: rect.minX, y: overlap.minY, width: overlap.minX - rect.minX,
                height: overlap.height),
            CGRect(
                x: overlap.maxX, y: overlap.minY, width: rect.maxX - overlap.maxX,
                height: overlap.height),
        ].filter { !$0.isEmpty }
    }
}
