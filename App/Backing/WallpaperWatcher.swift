import AppKit

/// Calls `onChange` when a desktop picture, its options or a dynamic wallpaper's picture
/// change. macOS posts no notification for that, so this polls, and checks on appearance changes.
@MainActor
final class WallpaperWatcher {
    var onChange: (() -> Void)?
    private var lastSettings: [String] = []
    private var task: Task<Void, Never>?
    private var themeObserver: NSObjectProtocol?

    func start() {
        guard task == nil else { return }
        lastSettings = Self.currentSettings()
        themeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                self?.check()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        if let themeObserver {
            DistributedNotificationCenter.default().removeObserver(themeObserver)
        }
        themeObserver = nil
    }

    private func check() {
        let settings = Self.currentSettings()
        guard settings != lastSettings else { return }
        lastSettings = settings
        Log.backing.info("wallpaper changed")
        onChange?()
    }

    /// Includes the modification date: the same file can be replaced.
    private static func currentSettings() -> [String] {
        let workspace = NSWorkspace.shared
        return NSScreen.screens.map { screen in
            let url = workspace.desktopImageURL(for: screen)
            let modified = url.flatMap {
                try? $0.resourceValues(forKeys: [.contentModificationDateKey])
                    .contentModificationDate
            }
            // Sorted: a dictionary's description has no fixed key order, so every check would
            // look like a change.
            let options = (workspace.desktopImageOptions(for: screen) ?? [:])
                .map { "\($0.key.rawValue)=\($0.value)" }.sorted()
            let picture =
                url.map { WallpaperPicture.index(of: $0, display: DisplayUUID(screen)) } ?? 0
            return
                "\(url?.path ?? "-") \(modified?.timeIntervalSince1970 ?? 0) \(picture) \(options)"
        }
    }
}
