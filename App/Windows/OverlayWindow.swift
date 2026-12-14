import AppKit

class OverlayWindow: NSWindow {
    init(frame: CGRect, collectionBehavior: NSWindow.CollectionBehavior) {
        super.init(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        self.collectionBehavior = collectionBehavior.union(.ignoresCycle)
    }

    /// Each window's last order since `takeOrders`, for finding order loops (`OrderLoop`).
    private(set) static var orders: [CGWindowID: (place: NSWindow.OrderingMode, relativeTo: Int)] =
        [:]

    static func takeOrders() -> [CGWindowID: (place: NSWindow.OrderingMode, relativeTo: Int)] {
        defer { orders = [:] }
        return orders
    }

    override func order(_ place: NSWindow.OrderingMode, relativeTo otherWindow: Int) {
        Self.orders[CGWindowID(windowNumber)] = (place, otherWindow)
        super.order(place, relativeTo: otherWindow)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
