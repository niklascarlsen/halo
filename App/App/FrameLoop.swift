import AppKit

/// `CGWindowListCreate`, which no header declares: just the window numbers, front to back.
private let windowListIDs = PrivateSymbol.load(
    "CGWindowListCreate",
    as: (@convention(c) (UInt32, CGWindowID) -> Unmanaged<CFArray>?).self)

/// Runs `onFrame` only as often as windows change, since reading the window list is Halo's main
/// cost. See docs/architecture.md, "The frame", and docs/macos-behavior.md, "Noticing changes".
@MainActor
final class FrameLoop: NSObject {
    /// Returns whether the window list changed since the last call.
    var onFrame: (() -> Bool)?
    /// Called when the on-screen window ids, front to back, have changed, ahead of `onFrame`.
    var onOrderChange: (([CGWindowID]) -> Void)?

    /// How long every-refresh updates continue after the last activity or change.
    private static let burstDuration: TimeInterval = 0.4
    private static let idleInterval: Duration = .milliseconds(250)
    private static let watchInterval: Duration = .milliseconds(33)
    private static let burstWatchInterval: DispatchTimeInterval = .milliseconds(2)

    private var displayLink: CADisplayLink?
    private var burstEnd = Date.distantPast
    private var idleTask: Task<Void, Never>?
    private var watchTask: Task<Void, Never>?
    private var burstWatch: DispatchSourceTimer?
    private var lastWindowIDs: CFArray?
    var pollsWindowIDs = true {
        didSet {
            guard !pollsWindowIDs else { return }
            watchTask?.cancel()
            watchTask = nil
        }
    }

    var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }
            if isPaused {
                burstEnd = .distantPast
                displayLink?.isPaused = true
                burstWatch?.cancel()
                burstWatch = nil
                idleTask?.cancel()
                watchTask?.cancel()
            } else {
                lastWindowIDs = nil
                startTimers()
                wake()
            }
        }
    }

    func start() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.attachToPrimaryScreen()
                self?.wake()
            }
        }
        attachToPrimaryScreen()
        if !isPaused { startTimers() }
        wake()
    }

    private func startTimers() {
        idleTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.idleInterval)
                self?.idleTick()
            }
        }
        guard pollsWindowIDs else { return }
        watchTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.watchInterval)
                self?.watchTick()
            }
        }
    }

    /// Drags call this for every mouse event, so a running burst is only extended.
    func wake() {
        guard !isPaused else { return }
        burstEnd = Date.now.addingTimeInterval(Self.burstDuration)
        guard let displayLink, displayLink.isPaused else { return }
        displayLink.isPaused = false
        startBurstWatch()
        runFrame()
    }

    private func attachToPrimaryScreen() {
        displayLink?.invalidate()
        guard let screen = NSScreen.screens.first else { return }
        let link = screen.displayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        link.isPaused = Date.now > burstEnd
        displayLink = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        runFrame()
        if Date.now > burstEnd {
            link.isPaused = true
            burstWatch?.cancel()
            burstWatch = nil
        }
    }

    private func idleTick() {
        guard !isPaused, displayLink?.isPaused ?? true else { return }
        if onFrame?() == true { wake() }
    }

    private func watchTick() {
        guard !isPaused, displayLink?.isPaused ?? true else { return }
        if windowOrderChanged() { wake() }
    }

    private func startBurstWatch() {
        guard burstWatch == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(
            deadline: .now(), repeating: Self.burstWatchInterval, leeway: .microseconds(200))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.windowOrderChanged() else { return }
                self.runFrame()
            }
        }
        timer.resume()
        burstWatch = timer
    }

    private func windowOrderChanged() -> Bool {
        let ids = windowListIDs?(CGWindowListOption.optionOnScreenOnly.rawValue, kCGNullWindowID)?
            .takeRetainedValue()
        defer { lastWindowIDs = ids }
        guard let lastWindowIDs, let ids, !CFEqual(lastWindowIDs, ids) else { return false }
        // The array holds the numbers themselves, not objects.
        onOrderChange?(
            (0..<CFArrayGetCount(ids)).map {
                CGWindowID(UInt(bitPattern: CFArrayGetValueAtIndex(ids, $0)))
            })
        return true
    }

    private func runFrame() {
        if onFrame?() == true {
            burstEnd = max(burstEnd, Date.now.addingTimeInterval(Self.burstDuration))
        }
    }
}
