import ApplicationServices

/// Maps an accessibility window to its window server id; there is no public way to do this.
private let getWindow = PrivateSymbol.load(
    "_AXUIElementGetWindow",
    as: (@convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError).self)

enum AX {
    static func attribute<T>(_ element: AXUIElement, _ name: String, as _: T.Type) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value as? T
    }

    static func windowID(of element: AXUIElement) -> CGWindowID? {
        var id: CGWindowID = 0
        guard let getWindow, getWindow(element, &id) == .success, id != 0 else { return nil }
        return id
    }

    static func isStandardWindow(_ element: AXUIElement) -> Bool {
        attribute(element, kAXSubroleAttribute, as: String.self) == kAXStandardWindowSubrole
    }
}
