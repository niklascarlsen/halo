import AppKit

/// Window server events for any window, through private SkyLight calls: there is no public API.
/// Per-window events come only for the windows last asked about, and each request replaces the
/// last, so every window is kept: those at start and created since, less those destroyed.
@MainActor
final class WindowEvents {
    /// Called on the main thread, never for Halo's own windows.
    var onChange: (() -> Void)?

    private typealias Callback =
        @convention(c) (UInt32, UnsafeMutableRawPointer?, Int, UnsafeMutableRawPointer?) -> Void
    private typealias Register =
        @convention(c) (Callback, UInt32, UnsafeMutableRawPointer?) -> Int32
    private typealias MainConnection = @convention(c) () -> Int32
    private typealias RequestNotifications =
        @convention(c) (Int32, UnsafePointer<UInt32>?, Int32) -> Int32

    /// Undocumented; see docs/macos-behavior.md, "Noticing changes".
    private enum Event: UInt32 {
        case created = 1325
        case destroyed = 1326
        case moved = 806
        case resized = 807
        case ordered = 808
        case shown = 815
        case hidden = 816
    }

    private let mainConnection = PrivateSymbol.load(
        "SLSMainConnectionID", as: MainConnection.self)
    private let register = PrivateSymbol.load("SLSRegisterNotifyProc", as: Register.self)
    private let requestNotifications = PrivateSymbol.load(
        "SLSRequestNotificationsForWindows", as: RequestNotifications.self)
    private var watched: Set<UInt32> = []
    private var needsRequest = false

    /// The one instance the C callback reaches.
    private static weak var current: WindowEvents?

    /// Returns false when the functions are missing; the caller then keeps polling.
    func start() -> Bool {
        guard let register, requestNotifications != nil, mainConnection != nil else {
            return false
        }
        Self.current = self
        let callback: Callback = { type, data, length, _ in
            let id: UInt32? =
                switch Event(rawValue: type) {
                case .created, .destroyed:
                    length >= 12 ? data?.load(fromByteOffset: 8, as: UInt32.self) : nil
                case .some:
                    length >= 4 ? data?.load(as: UInt32.self) : nil
                case nil: nil
                }
            guard let id else { return }
            let receive: @Sendable () -> Void = {
                MainActor.assumeIsolated { WindowEvents.current?.receive(type, window: id) }
            }
            if Thread.isMainThread { receive() } else { DispatchQueue.main.async(execute: receive) }
        }
        for event in [Event.created, .destroyed, .moved, .resized, .ordered, .shown, .hidden] {
            guard register(callback, event.rawValue, nil) == 0 else {
                Log.app.error("could not register window event \(event.rawValue)")
                return false
            }
        }
        let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[String: Any]]
        watched = Set(windows?.compactMap { $0[kCGWindowNumber as String] as? UInt32 } ?? [])
        request()
        return true
    }

    private func receive(_ type: UInt32, window: UInt32) {
        switch Event(rawValue: type) {
        case .created:
            watched.insert(window)
            requestSoon()
        case .destroyed:
            watched.remove(window)
            requestSoon()
        default: break
        }
        // Halo orders its own windows every frame; waking for that would keep the loop running.
        guard NSApp.window(withWindowNumber: Int(window)) == nil else { return }
        onChange?()
    }

    /// Windows come and go in bursts (menus, tooltips), so one request covers each burst.
    private func requestSoon() {
        guard !needsRequest else { return }
        needsRequest = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.request() }
        }
    }

    private func request() {
        needsRequest = false
        guard let mainConnection, let requestNotifications else { return }
        let ids = Array(watched)
        let result = ids.withUnsafeBufferPointer {
            requestNotifications(mainConnection(), $0.baseAddress, Int32($0.count))
        }
        if result != 0 { Log.app.error("window events request failed: \(result)") }
    }
}
