import AppKit
import SwiftUI

/// An app as the list shows it, by bundle id.
struct ListedApp: Identifiable {
    let id: String
    let name: String
    let icon: NSImage
    /// Set when another listed app has the same name, as a release and a debug build do.
    var isNameShared = false

    var iconView: some View {
        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
    }

    /// Apps with a Dock icon, as the user knows them; not Halo itself.
    static func running() -> [ListedApp] {
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0 != .current && $0.bundleIdentifier != nil
        }
        return sorted(
            apps.compactMap { app in
                guard let id = app.bundleIdentifier else { return nil }
                return ListedApp(
                    id: id, name: app.localizedName ?? id,
                    icon: app.icon ?? NSWorkspace.shared.icon(for: .application))
            })
    }

    /// A chosen app may not be running, or no longer be installed; then it shows its bundle id.
    static func chosen(_ bundleIDs: Set<String>) -> [ListedApp] {
        var apps = sorted(
            bundleIDs.map { id in
                if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id)
                    .first, let name = app.localizedName, let icon = app.icon
                {
                    return ListedApp(id: id, name: name, icon: icon)
                }
                guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
                else {
                    return ListedApp(
                        id: id, name: id, icon: NSWorkspace.shared.icon(for: .application))
                }
                return ListedApp(
                    id: id, name: name(of: url), icon: NSWorkspace.shared.icon(forFile: url.path))
            })
        let names = apps.map(\.name)
        for index in apps.indices {
            apps[index].isNameShared = names.filter { $0 == apps[index].name }.count > 1
        }
        return apps
    }

    /// The name the app gives itself, as the Dock shows it. The file name is a fallback: with a
    /// dot in it, as in "Editor.md.app", macOS shows its extension.
    private static func name(of url: URL) -> String {
        // Localized where the app localizes it.
        let bundle = Bundle(url: url)
        return bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent
    }

    private static func sorted(_ apps: [ListedApp]) -> [ListedApp] {
        apps.sorted {
            // By bundle id among apps of the same name, so they keep their order.
            switch $0.name.localizedStandardCompare($1.name) {
            case .orderedSame: $0.id < $1.id
            case let order: order == .orderedAscending
            }
        }
    }
}
