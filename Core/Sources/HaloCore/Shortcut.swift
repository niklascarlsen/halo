/// A global keyboard shortcut: a key, by its virtual key code (`kVK_*`), and modifier keys.
public struct Shortcut: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        // Stored in the settings: never renumber.
        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)
    }

    public let keyCode: Int
    public let modifiers: Modifiers

    public init(keyCode: Int, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Without Control, Option or Command a shortcut would take a key from typing; function
    /// keys may stand alone.
    public var isAllowed: Bool {
        !modifiers.isDisjoint(with: [.control, .option, .command])
            || Self.functionKeys.keys.contains(keyCode)
    }

    /// In the order macOS shows them: ⌃⌥⇧⌘.
    public var modifierSymbols: String {
        let symbols: [(Modifiers, String)] = [
            (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
        ]
        return symbols.filter { modifiers.contains($0.0) }.map(\.1).joined()
    }

    /// Carbon's `cmdKey`, `shiftKey`, `optionKey` and `controlKey`, for `RegisterEventHotKey`.
    public var carbonModifiers: Int {
        var mask = 0
        if modifiers.contains(.command) { mask |= 1 << 8 }
        if modifiers.contains(.shift) { mask |= 1 << 9 }
        if modifiers.contains(.option) { mask |= 1 << 11 }
        if modifiers.contains(.control) { mask |= 1 << 12 }
        return mask
    }

    /// Keys that type a character are named by the user's keyboard layout instead.
    public static func name(ofSpecialKey keyCode: Int) -> String? {
        functionKeys[keyCode] ?? otherSpecialKeys[keyCode]
    }

    private static let functionKeys: [Int: String] = [
        0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4", 0x60: "F5", 0x61: "F6", 0x62: "F7",
        0x64: "F8", 0x65: "F9", 0x6D: "F10", 0x67: "F11", 0x6F: "F12", 0x69: "F13",
        0x6B: "F14", 0x71: "F15", 0x6A: "F16", 0x40: "F17", 0x4F: "F18", 0x50: "F19",
        0x5A: "F20",
    ]

    private static let otherSpecialKeys: [Int: String] = [
        0x24: "↩", 0x4C: "⌤", 0x30: "⇥", 0x33: "⌫", 0x75: "⌦", 0x35: "⎋", 0x73: "↖",
        0x77: "↘", 0x74: "⇞", 0x79: "⇟", 0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑",
    ]

    public var stored: [Int] { [keyCode, modifiers.rawValue] }

    public init?(stored: [Int]) {
        guard stored.count == 2 else { return nil }
        self.init(keyCode: stored[0], modifiers: Modifiers(rawValue: stored[1]))
    }
}
