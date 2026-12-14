import Foundation
import HaloCore
import Observation

/// Halo's preferences in `UserDefaults`. Read them anywhere, but change them through what acts
/// on them (`Dimmer`, `BackingTracker`, `Shortcuts`, the app delegate): set here directly, a
/// value is stored but not applied.
@Observable @MainActor
final class Settings {
    static let shared = Settings()

    private enum Key {
        static let dimIntensity = "dimIntensity"
        static let didOfferLaunchAtLogin = "didOfferLaunchAtLogin"
        static let undimmedApps = "undimmedApps"
        static let backedApps = "backedApps"
        static let dimsDesktop = "dimsDesktop"
        static let isEnabled = "isEnabled"
        static let showsLevelInMenuBar = "showsLevelInMenuBar"
        static let shortcuts = "shortcuts"
    }

    private let defaults = UserDefaults.standard

    /// From 0 (no dimming) to 1 (black).
    var dimIntensity: Double {
        didSet { defaults.set(dimIntensity, forKey: Key.dimIntensity) }
    }

    /// Bundle ids of the apps whose windows are never dimmed; none until chosen.
    var undimmedApps: Set<String> {
        didSet { defaults.set(undimmedApps.sorted(), forKey: Key.undimmedApps) }
    }

    /// Bundle ids of the apps with the desktop picture behind their windows; none until chosen.
    var backedApps: Set<String> {
        didSet { defaults.set(backedApps.sorted(), forKey: Key.backedApps) }
    }

    /// Whether the desktop picture between the windows is dimmed too, or only the windows.
    var dimsDesktop: Bool {
        didSet { defaults.set(dimsDesktop, forKey: Key.dimsDesktop) }
    }

    /// Whether Halo dims and backs windows at all.
    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Key.isEnabled) }
    }

    /// Whether the menu bar item shows the dim level next to its symbol, or the symbol alone.
    var showsLevelInMenuBar: Bool {
        didSet { defaults.set(showsLevelInMenuBar, forKey: Key.showsLevelInMenuBar) }
    }

    private var shortcuts: [String: [Int]] {
        didSet { defaults.set(shortcuts, forKey: Key.shortcuts) }
    }

    func shortcut(for action: ShortcutAction) -> Shortcut? {
        shortcuts[action.rawValue].flatMap(Shortcut.init(stored:))
    }

    func setShortcut(_ shortcut: Shortcut?, for action: ShortcutAction) {
        shortcuts[action.rawValue] = shortcut?.stored
    }

    /// True only the first time it is asked, so Halo asks about opening at login once.
    func isFirstLaunchAtLoginOffer() -> Bool {
        guard !defaults.bool(forKey: Key.didOfferLaunchAtLogin) else { return false }
        defaults.set(true, forKey: Key.didOfferLaunchAtLogin)
        return true
    }

    private init() {
        dimIntensity = defaults.object(forKey: Key.dimIntensity) as? Double ?? 0.1
        undimmedApps = Set(defaults.stringArray(forKey: Key.undimmedApps) ?? [])
        backedApps = Set(defaults.stringArray(forKey: Key.backedApps) ?? [])
        dimsDesktop = defaults.object(forKey: Key.dimsDesktop) as? Bool ?? true
        isEnabled = defaults.object(forKey: Key.isEnabled) as? Bool ?? true
        showsLevelInMenuBar = defaults.object(forKey: Key.showsLevelInMenuBar) as? Bool ?? true
        shortcuts = defaults.dictionary(forKey: Key.shortcuts) as? [String: [Int]] ?? [:]
    }
}
