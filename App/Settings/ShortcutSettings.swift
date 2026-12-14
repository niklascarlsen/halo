import HaloCore
import SwiftUI

struct ShortcutSettings: View {
    let shortcuts: Shortcuts

    var body: some View {
        Form {
            Section {
                row(Text("Turn Halo on or off"), .toggle)
                row(Text("Dim more"), .dimMore)
                row(Text("Dim less"), .dimLess)
            } footer: {
                Text("Changing the dim level while Halo is off turns it on.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .glassWindowBackground()
    }

    private func row(_ title: Text, _ action: ShortcutAction) -> some View {
        LabeledContent {
            ShortcutRecorder(action: action, shortcuts: shortcuts)
        } label: {
            title
            if shortcuts.refused.contains(action) {
                Text("Another app uses this shortcut, so it does nothing.")
                    .foregroundStyle(.red)
            }
        }
    }
}
