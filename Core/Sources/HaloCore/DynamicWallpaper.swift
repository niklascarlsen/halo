import Foundation

/// Which picture of a dynamic HEIC wallpaper macOS shows, from the base64 property list in
/// its `apple_desktop:` XMP tags.
public struct DynamicWallpaper: Equatable, Sendable {
    public enum Schedule: Equatable, Sendable {
        case appearance
        case solar([SolarPicture])
        case timeOfDay([TimedPicture])
    }

    public struct SolarPicture: Equatable, Sendable {
        public let sun: SunPosition
        public let index: Int
    }

    public struct TimedPicture: Equatable, Sendable {
        /// From 0 (midnight) to 1.
        public let dayFraction: Double
        public let index: Int
    }

    /// The choice under the wallpaper in System Settings, stored as the `style` option.
    public enum Style: Equatable, Sendable {
        /// Follows the appearance.
        case automatic
        /// Follows the sun or the time of day where the wallpaper can, else the appearance.
        case dynamic
        case lightStill
        case darkStill

        public init(id: String?) {
            switch id {
            case "automatic": self = .automatic
            case "light": self = .lightStill
            case "dark": self = .darkStill
            default: self = .dynamic
            }
        }
    }

    public let schedule: Schedule
    public let light: Int?
    public let dark: Int?

    /// In the order they are tried.
    public static let tags = ["solar", "h24", "apr"]

    public init?(tag: String, plist: Any) {
        guard let plist = plist as? [String: Any] else { return nil }
        let appearance = (tag == "apr" ? plist : plist["ap"]) as? [String: Any]
        light = int(appearance?["l"])
        dark = int(appearance?["d"])
        switch tag {
        case "apr":
            guard light != nil, dark != nil else { return nil }
            schedule = .appearance
        case "solar":
            let pictures = (plist["si"] as? [[String: Any]] ?? []).compactMap { item in
                double(item["a"]).flatMap { altitude in
                    double(item["z"]).flatMap { azimuth in
                        int(item["i"]).map {
                            SolarPicture(
                                sun: SunPosition(altitude: altitude, azimuth: azimuth), index: $0)
                        }
                    }
                }
            }
            guard !pictures.isEmpty else { return nil }
            schedule = .solar(pictures)
        case "h24":
            let pictures = (plist["ti"] as? [[String: Any]] ?? []).compactMap { item in
                double(item["t"]).flatMap { fraction in
                    int(item["i"]).map { TimedPicture(dayFraction: fraction, index: $0) }
                }
            }
            guard !pictures.isEmpty else { return nil }
            schedule = .timeOfDay(pictures.sorted { $0.dayFraction < $1.dayFraction })
        default:
            return nil
        }
    }

    /// `dayFraction` is the local time of day from 0 to 1.
    public func pictureIndex(style: Style, isDark: Bool, sun: SunPosition, dayFraction: Double)
        -> Int
    {
        let byAppearance = (isDark ? dark : light) ?? 0
        switch (style, schedule) {
        case (.lightStill, _):
            return light ?? byAppearance
        case (.darkStill, _):
            return dark ?? byAppearance
        case (.automatic, _), (.dynamic, .appearance):
            return byAppearance
        case (.dynamic, .solar(let pictures)):
            return pictures.min { $0.sun.angle(to: sun) < $1.sun.angle(to: sun) }!.index
        case (.dynamic, .timeOfDay(let pictures)):
            // Before the first picture of the day, the last of the day before still shows.
            return (pictures.last { $0.dayFraction <= dayFraction } ?? pictures.last!).index
        }
    }
}

private func double(_ value: Any?) -> Double? {
    if let number = value as? NSNumber { return number.doubleValue }
    if let text = value as? String { return Double(text) }
    return nil
}

private func int(_ value: Any?) -> Int? {
    double(value).map { Int($0) }
}
