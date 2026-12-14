import AppKit

/// Marks the selected tab as a prominent item, as the system's selection is hard to read on
/// glass, and selects a tab on a click anywhere on it, not only on its symbol. See
/// docs/macos-behavior.md, "Settings window".
final class SettingsTabs: NSTabViewController {
    private var clickMonitor: Any?

    override func toolbarSelectableItemIdentifiers(_: NSToolbar) -> [NSToolbarItem.Identifier] {
        []
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        markSelectedTab()
        guard clickMonitor == nil else { return }
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) {
            [weak self] event in
            let location = event.locationInWindow
            let window = event.window
            let selected = MainActor.assumeIsolated { () -> Bool in
                guard let self, let index = self.tab(at: location, in: window) else { return false }
                self.selectedTabViewItemIndex = index
                return true
            }
            return selected ? nil : event
        }
    }

    override func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) {
        super.tabView(tabView, didSelect: item)
        markSelectedTab()
    }

    private func markSelectedTab() {
        guard let toolbar = view.window?.toolbar else { return }
        let selected = tabViewItems[selectedTabViewItemIndex].label
        for item in toolbar.items {
            item.style = item.label == selected ? .prominent : .plain
        }
    }

    /// Each tab is drawn by a view that AppKit reports as a button labeled like the tab.
    private func tab(at location: NSPoint, in clickedWindow: NSWindow?) -> Int? {
        guard let window = view.window, clickedWindow === window,
            let frameView = window.contentView?.superview
        else { return nil }
        let labels = tabViewItems.map(\.label)
        func find(in view: NSView) -> Int? {
            if view.accessibilityRole() == .button, let label = view.accessibilityLabel(),
                let index = labels.firstIndex(of: label),
                view.convert(view.bounds, to: nil).contains(location)
            {
                return index
            }
            return view.subviews.lazy.compactMap(find).first
        }
        return find(in: frameView)
    }
}
