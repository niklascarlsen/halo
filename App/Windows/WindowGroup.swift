import AppKit

/// A window and its child windows, which the window server orders as one: ordering below a
/// child puts a window below the whole group. The private SkyLight call waits for the server.
@MainActor
enum WindowGroup {
    private typealias MainConnectionID = @convention(c) () -> Int32
    private typealias AssociatedWindows =
        @convention(c) (Int32, CGWindowID) -> Unmanaged<
            CFArray
        >?

    private struct SkyLight {
        let connection: Int32
        let associatedWindows: AssociatedWindows
    }

    private static let skyLight: SkyLight? = {
        guard
            let handle = dlopen(
                "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
            let connection = dlsym(handle, "SLSMainConnectionID"),
            let associatedWindows = dlsym(handle, "SLSCopyAssociatedWindows")
        else {
            Log.app.error("SkyLight window groups missing; child windows are taken alone")
            return nil
        }
        return SkyLight(
            connection: unsafeBitCast(connection, to: MainConnectionID.self)(),
            associatedWindows: unsafeBitCast(associatedWindows, to: AssociatedWindows.self))
    }()

    static func members(of window: CGWindowID) -> Set<CGWindowID> {
        let ids =
            skyLight.flatMap {
                $0.associatedWindows($0.connection, window)?.takeRetainedValue() as? [NSNumber]
            } ?? []
        return Set(ids.map(\.uint32Value)).union([window])
    }
}
