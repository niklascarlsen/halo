import HaloCore
import SwiftUI

/// A button that shows an action's shortcut and, clicked, records a new one in its place.
struct ShortcutRecorder: View {
    let action: ShortcutAction
    let shortcuts: Shortcuts

    var body: some View {
        let shortcut = shortcuts.shortcut(for: action)
        let isRecording = shortcuts.recording == action
        let title =
            isRecording
            ? "Type Shortcut…"
            : shortcut?.displayName ?? "Record Shortcut"
        HStack(spacing: 6) {
            Button {
                if isRecording { shortcuts.stopRecording() } else { shortcuts.record(action) }
            } label: {
                Text(title).frame(width: 160)
            }
            // The row names the button; this says what it holds.
            .accessibilityValue(Text(title))
            Button {
                shortcuts.set(nil, for: action)
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help(Text("Remove Shortcut"))
            .accessibilityLabel(Text("Remove Shortcut"))
            .opacity(shortcut == nil || isRecording ? 0 : 1)
            .disabled(shortcut == nil || isRecording)
        }
    }
}
