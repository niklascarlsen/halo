import HaloCore
import SwiftUI

struct DimmingSettings: View {
    let dimmer: Dimmer

    var body: some View {
        let settings = Settings.shared
        Form {
            Section {
                LabeledContent("Dimming") {
                    HStack {
                        Slider(
                            value: Binding(
                                get: { settings.dimIntensity },
                                set: {
                                    dimmer.intensity = DimLevel.intensity(
                                        atStep: DimLevel.nearestStep(of: $0))
                                }),
                            in: 0...1
                        )
                        .labelsHidden()
                        .accessibilityLabel(Text("Dimming"))
                        Text(verbatim: "\(DimLevel.percent(settings.dimIntensity)) %")
                            .monospacedDigit()
                            .frame(width: 40, alignment: .trailing)
                    }
                }
                Toggle(
                    isOn: Binding(
                        get: { settings.dimsDesktop }, set: { dimmer.dimsDesktop = $0 })
                ) {
                    Text("Dim wallpaper")
                    Text("Turned off, only the windows behind are dimmed.")
                }
            }
            Section {
                AppList(chosen: settings.undimmedApps) { bundleID, isChosen in
                    dimmer.undimmedApps.set(bundleID, undimmed: isChosen)
                }
            } header: {
                Text("Apps never dimmed")
            } footer: {
                Text("Windows of these apps stay undimmed, with focus or without.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .glassWindowBackground()
    }
}
