import CoreGraphics

/// How the desktop picture fills its screen, from System Settings' wallpaper options.
public enum WallpaperFit: Equatable, Sendable {
    case fill
    case fit
    case stretch
    case center

    /// `scaling` is the raw `NSImageScaling` value from `NSWorkspace.desktopImageOptions`.
    public init(scaling: UInt, allowClipping: Bool) {
        switch scaling {
        case 0, 3:  // scaleProportionallyDown, scaleProportionallyUpOrDown
            self = allowClipping ? .fill : .fit
        case 1:  // scaleAxesIndependently
            self = .stretch
        default:  // scaleNone
            self = .center
        }
    }
}

extension WallpaperFit {
    /// Sizes in pixels. Below 1 the picture can be decoded that much smaller.
    public func scale(picture: CGSize, screen: CGSize) -> Double {
        let horizontal = screen.width / picture.width
        let vertical = screen.height / picture.height
        switch self {
        case .fill, .stretch: return max(horizontal, vertical)
        case .fit: return min(horizontal, vertical)
        case .center: return 1
        }
    }
}
