import AppKit
import ApplicationServices
import Observation

/// Whether Halo may use Accessibility, which only backings need, so it is asked for when the
/// first app is chosen for the desktop picture, never at launch. `AXIsProcessTrusted` lags one
/// change behind; see docs/macos-behavior.md, "Accessibility".
@Observable @MainActor
final class AccessibilityAccess {
    private(set) var isGranted = AccessibilityAccess.isAllowed
    @ObservationIgnored var onChange: ((Bool) -> Void)?

    @ObservationIgnored private var waiting: Timer?
    @ObservationIgnored private var closeChecks: Task<Void, Never>?

    func start() {
        // Posted a little before the answer changes.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkClosely() }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    /// Also puts Halo in the list in System Settings. The system shows its request only once.
    func request() {
        guard !isGranted else { return }
        // The value of kAXTrustedCheckOptionPrompt; the imported global is not concurrency-safe.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
        waiting?.invalidate()
        // Checked every second until granted, so a new user need not relaunch.
        waiting = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    private func update() {
        let granted = Self.isAllowed
        if granted {
            waiting?.invalidate()
            waiting = nil
        }
        guard granted != isGranted else { return }
        isGranted = granted
        Log.app.notice("accessibility \(granted ? "granted" : "taken back", privacy: .public)")
        onChange?(granted)
    }

    private func checkClosely() {
        closeChecks?.cancel()
        closeChecks = Task { [weak self] in
            for _ in 0..<20 {
                self?.update()
                do { try await Task.sleep(for: .milliseconds(10)) } catch { return }
            }
        }
    }

    /// Only a permitted app may create a tap that can change key presses; a listening one would
    /// be allowed. Thrown away before it is on a run loop, so no key press waits for it.
    private static var isAllowed: Bool {
        let callback: CGEventTapCallBack = { _, _, event, _ in Unmanaged.passUnretained(event) }
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .defaultTap,
                eventsOfInterest: CGEventMask(1) << CGEventType.keyDown.rawValue,
                callback: callback, userInfo: nil)
        else { return false }
        CFMachPortInvalidate(tap)
        return true
    }

    /// Asking again puts Halo back in the list when it is not there, as after `tccutil reset`.
    func openSystemSettings() {
        request()
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }
}
