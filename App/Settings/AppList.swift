import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The apps chosen for a setting, and a menu to add a running app or any app on disk.
struct AppList: View {
    let chosen: Set<String>
    let setChosen: (_ bundleID: String, _ isChosen: Bool) -> Void
    @State private var running: [ListedApp] = ListedApp.running()

    var body: some View {
        if chosen.isEmpty {
            Text("No apps").foregroundStyle(.secondary)
        }
        ForEach(ListedApp.chosen(chosen)) { app in
            HStack {
                app.iconView
                VStack(alignment: .leading) {
                    Text(app.name)
                    if app.isNameShared {
                        Text(verbatim: app.id).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    setChosen(app.id, false)
                } label: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help(Text("Remove \(app.name)"))
            }
        }
        Menu {
            ForEach(running.filter { !chosen.contains($0.id) }) { app in
                Button {
                    setChosen(app.id, true)
                } label: {
                    Label {
                        Text(app.name)
                    } icon: {
                        Image(nsImage: app.icon)
                    }
                }
            }
            Divider()
            Button("Other App…", action: chooseOther)
        } label: {
            Text("Add App")
        }
        .fixedSize()
        .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(
                for: NSWorkspace.didLaunchApplicationNotification)
        ) { _ in running = ListedApp.running() }
        .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(
                for: NSWorkspace.didTerminateApplicationNotification)
        ) { _ in running = ListedApp.running() }
    }

    private func chooseOther() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let bundleID = Bundle(url: url)?.bundleIdentifier else { continue }
            setChosen(bundleID, true)
        }
    }
}
