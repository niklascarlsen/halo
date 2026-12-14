import AppKit
import HaloCore

/// The desktop picture of one screen, as configured in System Settings and as shown now.
struct Wallpaper {
    /// In Cocoa coordinates.
    let screenFrame: CGRect
    let image: CGImage
    let fit: WallpaperFit
    let fillColor: CGColor

    /// Also names the screens whose picture cannot be read: macOS keeps showing a moved or
    /// deleted picture, but its settings still point to the old file.
    @MainActor
    static func current() -> (wallpapers: [Wallpaper], unreadableScreens: [String]) {
        var unreadableScreens: [String] = []
        var loaded: [String: CGImage] = [:]
        let wallpapers = NSScreen.screens.compactMap { screen in
            let wallpaper = Wallpaper(screen: screen, loaded: &loaded)
            if wallpaper == nil {
                Log.backing.error(
                    "no readable wallpaper for \(screen.localizedName, privacy: .public)")
                unreadableScreens.append(screen.localizedName)
            }
            return wallpaper
        }
        previousPictures = lastPictures
        lastPictures = loaded
        return (wallpapers, unreadableScreens)
    }

    /// Every Space change loads the pictures again, and decoding blocks the main thread. Two
    /// loads, so going back and forth between Spaces with different pictures finds both.
    @MainActor private static var lastPictures: [String: CGImage] = [:]
    @MainActor private static var previousPictures: [String: CGImage] = [:]

    var contentsGravity: CALayerContentsGravity {
        switch fit {
        case .fill: .resizeAspectFill
        case .fit: .resizeAspect
        case .stretch: .resize
        case .center: .center
        }
    }
}

// In an extension, so the memberwise initializer stays.
extension Wallpaper {
    @MainActor
    fileprivate init?(screen: NSScreen, loaded: inout [String: CGImage]) {
        let workspace = NSWorkspace.shared
        guard let url = workspace.desktopImageURL(for: screen),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        let options = workspace.desktopImageOptions(for: screen) ?? [:]
        let scaling =
            (options[.imageScaling] as? NSNumber)?.uintValue
            ?? NSImageScaling.scaleProportionallyUpOrDown.rawValue
        let allowClipping = (options[.allowClipping] as? NSNumber)?.boolValue ?? true
        let fit = WallpaperFit(scaling: scaling, allowClipping: allowClipping)
        var index = WallpaperPicture.index(of: url, display: DisplayUUID(screen))
        if index >= CGImageSourceGetCount(source) { index = 0 }
        let size = Self.pixelSize(of: source, at: index)
        let screenPixels = CGSize(
            width: screen.frame.width * screen.backingScaleFactor,
            height: screen.frame.height * screen.backingScaleFactor)
        let scale = size.map { fit.scale(picture: $0, screen: screenPixels) } ?? 1
        // Decoded no larger than it shows, to save memory.
        let maxPixels = size.flatMap {
            scale < 1 ? Int((max($0.width, $0.height) * scale).rounded(.up)) : nil
        }
        let modified =
            (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate?.timeIntervalSince1970 ?? 0
        let key = "\(url.path) \(modified) \(index) \(maxPixels ?? 0)"
        let cached = loaded[key] ?? Self.lastPictures[key] ?? Self.previousPictures[key]
        guard let image = cached ?? Self.decode(source, at: index, maxPixels: maxPixels) else {
            return nil
        }
        loaded[key] = image
        self.init(
            screenFrame: screen.frame, image: image, fit: fit,
            fillColor: (options[.fillColor] as? NSColor)?.cgColor ?? NSColor.black.cgColor)
    }

    private static func pixelSize(of source: CGImageSource, at index: Int) -> CGSize? {
        guard
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil)
                as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return CGSize(width: width, height: height)
    }

    private static func decode(_ source: CGImageSource, at index: Int, maxPixels: Int?)
        -> CGImage?
    {
        guard let maxPixels else { return CGImageSourceCreateImageAtIndex(source, index, nil) }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
    }
}
