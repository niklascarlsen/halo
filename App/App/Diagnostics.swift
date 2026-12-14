import AppKit
import HaloCore
import OSLog

/// A bug report for the clipboard. Apps appear only as bundle ids, and no window contents.
enum Diagnostics {
    @MainActor
    static func copy(accessibilityGranted: Bool, unreadableWallpaperScreens: [String]) {
        let summary = summary(
            accessibilityGranted: accessibilityGranted,
            unreadableWallpaperScreens: unreadableWallpaperScreens)
        // Reading the log store takes a moment; the menu is closed by then.
        Task.detached {
            let report = summary + "\n\nLog since launch:\n" + log()
            await MainActor.run {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(report, forType: .string)
            }
        }
    }

    @MainActor
    private static func summary(accessibilityGranted: Bool, unreadableWallpaperScreens: [String])
        -> String
    {
        let info = Bundle.main.infoDictionary
        let settings = Settings.shared
        let screens = NSScreen.screens.map { screen in
            "  \(screen.localizedName): \(screen.frame), scale \(screen.backingScaleFactor)"
        }
        let shortcuts = ShortcutAction.allCases.map { action in
            "\(action): \(settings.shortcut(for: action).map { $0.displayName } ?? "none")"
        }
        return [
            "Halo \(info?["CFBundleShortVersionString"] as? String ?? "?")",
            "macOS \(ProcessInfo.processInfo.operatingSystemVersionString), \(model())",
            "Screens:\n" + screens.joined(separator: "\n"),
            "Accessibility: \(accessibilityGranted ? "granted" : "not granted")",
            "Unreadable wallpapers: \(unreadableWallpaperScreens.isEmpty ? "none" : unreadableWallpaperScreens.joined(separator: ", "))",
            "On: \(settings.isEnabled), level \(DimLevel.percent(settings.dimIntensity)) %, dims desktop: \(settings.dimsDesktop)",
            "Never dimmed: \(settings.undimmedApps.sorted().joined(separator: ", "))",
            "Wallpaper behind: \(settings.backedApps.sorted().joined(separator: ", "))",
            "Shortcuts: \(shortcuts.joined(separator: ", "))",
        ].joined(separator: "\n")
    }

    private static func model() -> String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var model = [UInt8](repeating: 0, count: size)
        sysctlbyname("hw.model", &model, &size, nil, 0)
        return String(decoding: model.prefix { $0 != 0 }, as: UTF8.self)
    }

    private static func log() -> String {
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier),
            let entries = try? store.getEntries(
                matching: NSPredicate(format: "subsystem == %@", "com.niklascarlsen.halo"))
        else { return "(not readable)" }
        let lines = entries.compactMap { entry -> String? in
            guard let entry = entry as? OSLogEntryLog else { return nil }
            return "\(entry.date.formatted(.iso8601)) \(entry.category): \(entry.composedMessage)"
        }
        // The last lines matter most, and a report should stay small enough to paste.
        return lines.suffix(500).joined(separator: "\n")
    }
}
