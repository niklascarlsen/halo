import Testing

@testable import HaloCore

struct ShortcutTests {
    private let fKey12 = 0x6F
    private let aKey = 0x00

    @Test func showsModifiersInTheOrderMacOSDoes() {
        let shortcut = Shortcut(keyCode: aKey, modifiers: [.command, .shift, .option, .control])
        #expect(shortcut.modifierSymbols == "⌃⌥⇧⌘")
    }

    @Test func needsControlOptionOrCommandUnlessAFunctionKey() {
        #expect(!Shortcut(keyCode: aKey, modifiers: []).isAllowed)
        #expect(!Shortcut(keyCode: aKey, modifiers: [.shift]).isAllowed)
        #expect(Shortcut(keyCode: aKey, modifiers: [.option]).isAllowed)
        #expect(Shortcut(keyCode: fKey12, modifiers: []).isAllowed)
    }

    @Test func givesCarbonTheModifiersItKnows() {
        // controlKey | optionKey | cmdKey from Carbon's Events.h.
        let shortcut = Shortcut(keyCode: fKey12, modifiers: [.control, .option, .command])
        #expect(shortcut.carbonModifiers == 0x1000 | 0x0800 | 0x0100)
        #expect(Shortcut(keyCode: aKey, modifiers: [.shift]).carbonModifiers == 0x0200)
    }

    @Test func comesBackFromTheSettingsAsStored() {
        let shortcut = Shortcut(keyCode: aKey, modifiers: [.control, .shift])
        #expect(Shortcut(stored: shortcut.stored) == shortcut)
        #expect(Shortcut(stored: []) == nil)
    }
}
