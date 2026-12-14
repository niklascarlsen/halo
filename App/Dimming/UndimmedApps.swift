import AppKit

/// Kept by bundle id; the frame loop asks by pid, so pids are looked up when apps launch or
/// quit rather than on every frame.
@MainActor
final class UndimmedApps {
    var bundleIDs: Set<String> { Settings.shared.undimmedApps }
    private(set) var pids: Set<pid_t> = []

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
        ] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshPIDs() }
            }
        }
        refreshPIDs()
    }

    func set(_ bundleID: String, undimmed: Bool) {
        if undimmed {
            Settings.shared.undimmedApps.insert(bundleID)
        } else {
            Settings.shared.undimmedApps.remove(bundleID)
        }
        refreshPIDs()
    }

    private func refreshPIDs() {
        pids = Set(
            NSWorkspace.shared.runningApplications
                .filter { $0.bundleIdentifier.map(bundleIDs.contains) ?? false }
                .map(\.processIdentifier))
    }
}
