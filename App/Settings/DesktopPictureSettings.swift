import SwiftUI

struct DesktopPictureSettings: View {
    let backings: BackingTracker
    let access: AccessibilityAccess

    var body: some View {
        let backedApps = Settings.shared.backedApps
        Form {
            if !access.isGranted && !backedApps.isEmpty {
                Section {
                    LabeledContent {
                        Button(
                            "Open Privacy Settings", action: access.openSystemSettings)
                    } label: {
                        Label {
                            Text("Allow Halo to use Accessibility")
                            Text(
                                "Halo follows these apps' windows through Accessibility. Until it is allowed, they show what is behind them."
                            )
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.yellow)
                        }
                    }
                }
            }
            Section {
                AppList(chosen: backedApps) { bundleID, isChosen in
                    backings.set(bundleID, backed: isChosen)
                    // Asked for here, where it is needed, and not at launch.
                    if isChosen { access.request() }
                }
            } header: {
                Text("Apps with wallpaper behind")
            } footer: {
                Text(
                    "Windows of these apps show your wallpaper behind them, never the windows or the dimming behind. Meant for apps with translucent windows, such as a terminal with its opacity below 100 %. Halo asks for Accessibility permission to follow their windows."
                )
                .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .glassWindowBackground()
    }
}
