import AppKit

/// Which kind of Space each screen shows, through private SkyLight calls: there is no public API.
@MainActor
enum Spaces {
    private typealias MainConnectionID = @convention(c) () -> Int32
    private typealias CurrentSpace = @convention(c) (Int32, CFString) -> UInt64
    private typealias SpaceType = @convention(c) (Int32, UInt64) -> Int32

    private struct SkyLight {
        let connection: Int32
        let currentSpace: CurrentSpace
        let spaceType: SpaceType
    }

    private static let fullScreenType: Int32 = 4

    private static let skyLight: SkyLight? = {
        guard
            let handle = dlopen(
                "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
            let connection = dlsym(handle, "SLSMainConnectionID"),
            let currentSpace = dlsym(handle, "SLSManagedDisplayGetCurrentSpace"),
            let spaceType = dlsym(handle, "SLSSpaceGetType")
        else {
            Log.app.error("SkyLight space functions missing; full screen Spaces get dimmed")
            return nil
        }
        return SkyLight(
            connection: unsafeBitCast(connection, to: MainConnectionID.self)(),
            currentSpace: unsafeBitCast(currentSpace, to: CurrentSpace.self),
            spaceType: unsafeBitCast(spaceType, to: SpaceType.self))
    }()

    /// Windows that join all Spaces cannot be ordered below a full screen app's windows, so Halo
    /// leaves those screens alone.
    static func showsFullScreenApp(_ display: DisplayUUID) -> Bool {
        guard let skyLight else { return false }
        let space = skyLight.currentSpace(skyLight.connection, display.string as CFString)
        return skyLight.spaceType(skyLight.connection, space) == fullScreenType
    }

    /// `bounds` is in Quartz coordinates.
    static func showsFullScreenApp(under bounds: CGRect) -> Bool {
        let middle = CGPoint(x: bounds.midX, y: bounds.midY)
        guard
            let screen = NSScreen.screens.first(where: {
                NSScreen.flipped($0.frame).contains(middle)
            }),
            let display = DisplayUUID(screen)
        else { return false }
        return showsFullScreenApp(display)
    }
}
