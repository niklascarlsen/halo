import Foundation

/// Reads macOS's wallpaper settings store
/// (`~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`).
public enum WallpaperStore {
    /// Such as `light` for "Light (Still)". The display's own settings win over those for all.
    public static func styleID(in store: [String: Any], display: String) -> String? {
        let displays = store["Displays"] as? [String: Any]
        let candidates = [displays?[display], store["AllSpacesAndDisplays"]]
        for case let settings as [String: Any] in candidates {
            guard let desktop = settings["Desktop"] as? [String: Any],
                let content = desktop["Content"] as? [String: Any],
                let encoded = content["EncodedOptionValues"] as? Data,
                let options = try? PropertyListSerialization.propertyList(
                    from: encoded, format: nil) as? [String: Any]
            else { continue }
            let values = options["values"] as? [String: Any]
            let style = values?["style"] as? [String: Any]
            let picker = style?["picker"] as? [String: Any]
            let choice = picker?["_0"] as? [String: Any]
            return choice?["id"] as? String
        }
        return nil
    }
}
