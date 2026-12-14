import Carbon.HIToolbox
import HaloCore

/// Global hotkeys through Carbon's `RegisterEventHotKey`, which needs no permission.
@MainActor
final class HotKeys {
    private var actions: [UInt32: () -> Void] = [:]
    private var references: [UInt32: EventHotKeyRef] = [:]

    init() {
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(), hotKeyHandler, 1, &spec,
            Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    /// Puts `shortcut` in place of whatever `id` had. Returns false when the system refuses
    /// it, which it does when another app has registered the same shortcut.
    func set(_ shortcut: Shortcut, id: UInt32, action: @escaping () -> Void) -> Bool {
        remove(id: id)
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(shortcut.keyCode), UInt32(shortcut.carbonModifiers),
            EventHotKeyID(signature: Self.signature, id: id), GetApplicationEventTarget(), 0,
            &reference)
        guard status == noErr, let reference else {
            Log.app.error(
                "hot key \(shortcut.modifierSymbols, privacy: .public) \(shortcut.keyCode) not registered (\(status))"
            )
            return false
        }
        actions[id] = action
        references[id] = reference
        return true
    }

    func remove(id: UInt32) {
        if let reference = references.removeValue(forKey: id) { UnregisterEventHotKey(reference) }
        actions[id] = nil
    }

    fileprivate func handle(_ id: UInt32) {
        actions[id]?()
    }

    /// "HALO", telling Halo's hotkeys apart from any other in the process.
    private static let signature = OSType(0x4841_4C4F)
}

private func hotKeyHandler(
    _: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event, let userData else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
    let id = hotKeyID.id
    // Carbon delivers hot key events on the main thread.
    let hotKeys = Unmanaged<HotKeys>.fromOpaque(userData)
    MainActor.assumeIsolated {
        hotKeys.takeUnretainedValue().handle(id)
    }
    return noErr
}
