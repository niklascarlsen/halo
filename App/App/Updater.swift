import AppKit
import Sparkle

/// Updates Halo through Sparkle. An update window behind other apps' windows is easy to miss,
/// so a background check shows one at once only in focus; otherwise `onPendingUpdate` says so.
@MainActor
final class Updater: NSObject, SPUStandardUserDriverDelegate {
    /// Called with the version of an update that waits to be shown, and nil once it has been.
    var onPendingUpdate: ((String?) -> Void)?

    private var controller: SPUStandardUpdaterController?

    /// Nil in a local build: Sparkle would replace it with the latest release.
    init?(version: String) {
        guard version != "0.0.0" else { return nil }
        super.init()
        controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    }

    /// Checks now, or brings an update that waits to be shown into focus.
    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }

    var canCheckForUpdates: Bool { controller?.updater.canCheckForUpdates ?? false }

    // Sparkle calls its user driver's delegate on the main thread.

    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(
        _: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        immediateFocus
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state _: SPUUserUpdateState
    ) {
        guard !handleShowingUpdate else { return }
        let version = update.displayVersionString
        MainActor.assumeIsolated { onPendingUpdate?(version) }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate _: SUAppcastItem) {
        MainActor.assumeIsolated { onPendingUpdate?(nil) }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        MainActor.assumeIsolated { onPendingUpdate?(nil) }
    }
}
