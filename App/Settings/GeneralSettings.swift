import AppKit
import SwiftUI

struct GeneralSettings: View {
    @State private var opensAtLogin = LaunchAtLogin.isEnabled
    @State private var needsApproval = LaunchAtLogin.needsApproval

    var body: some View {
        let settings = Settings.shared
        Form {
            Section {
                Toggle(
                    "Open at login",
                    isOn: Binding(
                        get: { opensAtLogin },
                        set: {
                            LaunchAtLogin.set($0)
                            refresh()
                        }))
                if needsApproval {
                    LabeledContent {
                        Button("Open Login Items", action: LaunchAtLogin.openSystemSettings)
                    } label: {
                        Text("Allow Halo in System Settings")
                        Text("macOS opens Halo at login once it is allowed there.")
                    }
                }
                Toggle(
                    "Show dim level in menu bar",
                    isOn: Binding(
                        get: { settings.showsLevelInMenuBar },
                        set: { settings.showsLevelInMenuBar = $0 }))
            }
            Section {
                LabeledContent("Version") {
                    Text(verbatim: Self.version).textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
        .glassWindowBackground()
        // The system owns opening at login; it may have changed in System Settings meanwhile.
        .onReceive(
            NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
        ) { _ in refresh() }
    }

    private func refresh() {
        opensAtLogin = LaunchAtLogin.isEnabled
        needsApproval = LaunchAtLogin.needsApproval
    }

    /// The build number is the version too, so it is not shown. A local build is 0.0.0.
    private static let version =
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
}
