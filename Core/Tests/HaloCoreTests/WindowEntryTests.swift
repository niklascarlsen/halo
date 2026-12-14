import CoreGraphics
import Testing

@testable import HaloCore

struct WindowEntryTests {
    @Test func readsWindowServerInfo() {
        let info: [String: Any] = [
            kCGWindowNumber as String: CGWindowID(73),
            kCGWindowOwnerPID as String: pid_t(3174),
            kCGWindowLayer as String: 0,
            kCGWindowAlpha as String: 1.0,
            kCGWindowBounds as String: CGRect(x: 1308, y: 56, width: 2504, height: 1328)
                .dictionaryRepresentation,
        ]
        let entry = WindowEntry(info: info)
        #expect(entry?.id == 73)
        #expect(entry?.pid == 3174)
        #expect(entry?.bounds == CGRect(x: 1308, y: 56, width: 2504, height: 1328))
    }

    @Test func rejectsInfoWithoutBounds() {
        let info: [String: Any] = [
            kCGWindowNumber as String: CGWindowID(1), kCGWindowOwnerPID as String: pid_t(1),
        ]
        #expect(WindowEntry(info: info) == nil)
    }
}
