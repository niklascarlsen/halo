import AppKit
import HaloCore

/// Picks the picture macOS shows from a wallpaper file: the only one of a plain image, or the
/// one for the current appearance, time or sun position of a dynamic HEIC.
@MainActor
enum WallpaperPicture {
    /// Parsed dynamic wallpapers by file and modification date; nil for plain images.
    private static var cache: [String: DynamicWallpaper?] = [:]

    /// The time zone's reference place, which macOS uses for solar wallpapers when it does
    /// not use Location Services.
    private static let place: Coordinate? = {
        let zoneTab = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8)
        return zoneTab.flatMap { Coordinate.of(timeZone: TimeZone.current.identifier, zoneTab: $0) }
    }()

    /// The picture macOS shows now, 0 for a plain image. Polled, so files are parsed once.
    static func index(of url: URL, display: DisplayUUID?) -> Int {
        guard let dynamic = dynamic(at: url) else { return 0 }
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let now = Date.now
        let sun =
            place.map { SunPosition(at: now, from: $0) } ?? SunPosition(altitude: 0, azimuth: 0)
        let components = Calendar.current.dateComponents([.hour, .minute, .second], from: now)
        let seconds =
            (components.hour ?? 0) * 3600 + (components.minute ?? 0) * 60
            + (components.second ?? 0)
        let style = DynamicWallpaper.Style(id: display.flatMap(styleID(for:)))
        return dynamic.pictureIndex(
            style: style, isDark: isDark, sun: sun, dayFraction: Double(seconds) / 86400)
    }

    private static let storeURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
    private static var store: (modified: Date?, contents: [String: Any])?

    /// Read again only when the store file changed.
    private static func styleID(for display: DisplayUUID) -> String? {
        let modified = try? storeURL.resourceValues(forKeys: [.contentModificationDateKey])
            .contentModificationDate
        if store == nil || store?.modified != modified {
            let contents = (try? Data(contentsOf: storeURL)).flatMap {
                try? PropertyListSerialization.propertyList(from: $0, format: nil)
            }
            store = (modified, contents as? [String: Any] ?? [:])
        }
        return WallpaperStore.styleID(in: store?.contents ?? [:], display: display.string)
    }

    private static func dynamic(at url: URL) -> DynamicWallpaper? {
        let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            .contentModificationDate
        let key = "\(url.path) \(modified?.timeIntervalSince1970 ?? 0)"
        if let cached = cache[key] { return cached }
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        let parsed = source.flatMap { CGImageSourceGetCount($0) > 1 ? parse($0) : nil }
        cache[key] = parsed
        return parsed
    }

    private static func parse(_ source: CGImageSource) -> DynamicWallpaper? {
        guard let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil) else { return nil }
        for tag in DynamicWallpaper.tags {
            guard
                let entry = CGImageMetadataCopyTagWithPath(
                    metadata, nil, "apple_desktop:\(tag)" as CFString),
                let encoded = CGImageMetadataTagCopyValue(entry) as? String,
                let data = Data(base64Encoded: encoded),
                let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
                let dynamic = DynamicWallpaper(tag: tag, plist: plist)
            else { continue }
            return dynamic
        }
        return nil
    }
}
