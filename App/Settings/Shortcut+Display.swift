import AppKit
import Carbon.HIToolbox
import HaloCore

extension Shortcut {
    init(keyCode: UInt16, flags: NSEvent.ModifierFlags) {
        var modifiers: Modifiers = []
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        self.init(keyCode: Int(keyCode), modifiers: modifiers)
    }

    /// As macOS shows shortcuts, such as ⌃⌥⌘F12 or ⌘K.
    var displayName: String {
        modifierSymbols + keyName
    }

    private var keyName: String {
        if let name = Self.name(ofSpecialKey: keyCode) { return name }
        if keyCode == kVK_Space { return "Space" }
        return Self.character(ofKey: keyCode)?.uppercased() ?? "#\(keyCode)"
    }

    /// What the key types in the current keyboard layout without modifiers: key codes name
    /// places on the keyboard, not characters.
    private static func character(ofKey keyCode: Int) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let layout = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = layout.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return OSStatus(paramErr) }
            return UCKeyTranslate(
                base.assumingMemoryBound(to: UCKeyboardLayout.self), UInt16(keyCode),
                UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeyState, characters.count,
                &length, &characters)
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }
}
