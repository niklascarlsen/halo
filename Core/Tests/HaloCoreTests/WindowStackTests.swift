import CoreGraphics
import Testing

@testable import HaloCore

struct WindowStackTests {
    let ownPID: pid_t = 99
    let ultrawide = CGRect(x: 0, y: 0, width: 5120, height: 1440)
    let laptop = CGRect(x: 1894, y: 1440, width: 2056, height: 1329)

    func window(_ id: CGWindowID, pid: pid_t = 1, x: CGFloat = 100, y: CGFloat = 100)
        -> WindowEntry
    {
        WindowEntry(id: id, pid: pid, bounds: CGRect(x: x, y: y, width: 800, height: 600))
    }

    @Test func normalWindowOfAnApp() {
        let list = [
            WindowEntry(
                id: 1, pid: 5, layer: 25, bounds: CGRect(x: 0, y: 0, width: 500, height: 500)),
            window(2, pid: 6),
        ]
        #expect(!WindowStack.hasNormalWindow(of: 5, in: list))
        #expect(WindowStack.hasNormalWindow(of: 6, in: list))
    }

    @Test func lowestOfThePidsBelowTheIndex() {
        let list = [window(1, pid: 7), window(2), window(3, pid: 7), window(4, pid: 8), window(5)]
        #expect(WindowStack.lowest(of: [7, 8], on: ultrawide, in: list, after: 0)?.id == 4)
        #expect(WindowStack.lowest(of: [7], on: ultrawide, in: list, after: 0)?.id == 3)
        #expect(WindowStack.lowest(of: [7], on: ultrawide, in: list, after: 2) == nil)
        #expect(WindowStack.lowest(of: [7], on: laptop, in: list, after: 0) == nil)
    }

    @Test func lowestIndexOfAGroupIsItsLastMember() {
        // A child window over its window, then Halo's backing and another app.
        let list = [window(1, pid: 7), window(2, pid: 7), window(3, pid: ownPID), window(4)]
        #expect(WindowStack.lowestIndex(of: [1, 2], from: 0, in: list) == 1)
        #expect(WindowStack.lowestIndex(of: [1], from: 0, in: list) == 0)
        #expect(WindowStack.lowestIndex(of: [4], from: 2, in: list) == 3)
        #expect(WindowStack.lowestIndex(of: [9], from: 2, in: list) == 2)
    }

    @Test func isAboveAllowsOnlyOwnWindowsBetween() {
        let list = [window(1, pid: ownPID), window(2, pid: ownPID), window(3)]
        #expect(WindowStack.isAbove(1, anchor: 3, in: list, onlyPassing: ownPID))
        #expect(!WindowStack.isAbove(3, anchor: 1, in: list, onlyPassing: ownPID))
        let crowded = [window(1, pid: ownPID), window(2), window(3)]
        #expect(!WindowStack.isAbove(1, anchor: 3, in: crowded, onlyPassing: ownPID))
    }

    @Test func topmostSkipsOwnWindows() {
        let list = [window(1, pid: ownPID), window(2), window(3)]
        #expect(WindowStack.topmost(on: ultrawide, in: list, ignoring: ownPID)?.id == 2)
    }

    @Test func topmostSkipsFloatingHiddenAndTinyWindows() {
        let list = [
            WindowEntry(
                id: 1, pid: 1, layer: 3, bounds: CGRect(x: 0, y: 0, width: 500, height: 500)),
            WindowEntry(
                id: 2, pid: 1, alpha: 0, bounds: CGRect(x: 0, y: 0, width: 500, height: 500)),
            WindowEntry(id: 3, pid: 1, bounds: CGRect(x: 0, y: 0, width: 40, height: 500)),
            window(4),
        ]
        #expect(WindowStack.topmost(on: ultrawide, in: list, ignoring: ownPID)?.id == 4)
    }

    @Test func aQuittingAppsFadedWindowIsNeitherTopNorFocused() {
        // On ⌘Q the window fades out but stays listed above the next app's window.
        let quitting = WindowEntry(
            id: 1, pid: 5, alpha: 0.004, bounds: CGRect(x: 100, y: 320, width: 1013, height: 805))
        let list = [quitting, window(2, pid: 6)]
        #expect(WindowStack.topmost(on: ultrawide, in: list, ignoring: ownPID)?.id == 2)
        #expect(!WindowStack.hasNormalWindow(of: 5, in: list))
    }

    @Test func topmostIsPerScreenByCenter() {
        let list = [window(1, x: 2000, y: 1500), window(2)]
        #expect(WindowStack.topmost(on: ultrawide, in: list, ignoring: ownPID)?.id == 2)
        #expect(WindowStack.topmost(on: laptop, in: list, ignoring: ownPID)?.id == 1)
    }

    @Test func topmostIsNilOnAnEmptyScreen() {
        #expect(WindowStack.topmost(on: laptop, in: [window(1)], ignoring: ownPID) == nil)
    }

    @Test func immediatelyBelowNeedsTheNextWindow() {
        let list = [window(1), window(2), window(3)]
        #expect(WindowStack.isImmediatelyBelow(2, anchor: 1, in: list))
        #expect(!WindowStack.isImmediatelyBelow(3, anchor: 1, in: list))
        #expect(!WindowStack.isImmediatelyBelow(1, anchor: 3, in: list))
        #expect(!WindowStack.isImmediatelyBelow(2, anchor: 7, in: list))
    }

    @Test func immediatelyBelowInPlainIDs() {
        let ids: [CGWindowID] = [1, 2, 3]
        #expect(WindowStack.isImmediatelyBelow(2, anchor: 1, in: ids))
        #expect(!WindowStack.isImmediatelyBelow(3, anchor: 1, in: ids))
        #expect(!WindowStack.isImmediatelyBelow(1, anchor: 3, in: ids))
    }

    @Test func belowMayOnlyPassOwnWindows() {
        let list = [window(1), window(2, pid: ownPID), window(3, pid: ownPID), window(4)]
        #expect(WindowStack.isBelow(3, anchor: 1, in: list, onlyPassing: ownPID))
        let crowded = [window(1), window(5), window(3, pid: ownPID)]
        #expect(!WindowStack.isBelow(3, anchor: 1, in: crowded, onlyPassing: ownPID))
        #expect(!WindowStack.isBelow(1, anchor: 3, in: list, onlyPassing: ownPID))
    }
}
