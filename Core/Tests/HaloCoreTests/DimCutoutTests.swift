import CoreGraphics
import Testing

@testable import HaloCore

struct DimCutoutTests {
    let ownPID: pid_t = 99
    let undimmedPID: pid_t = 7
    let ultrawide = CGRect(x: 0, y: 0, width: 5120, height: 1440)
    let laptop = CGRect(x: 1894, y: 1440, width: 2056, height: 1329)

    func window(_ id: CGWindowID, pid: pid_t = 1, x: CGFloat = 100, y: CGFloat = 100) -> WindowEntry
    {
        WindowEntry(id: id, pid: pid, bounds: CGRect(x: x, y: y, width: 800, height: 600))
    }

    func cutouts(
        on screen: CGRect? = nil, _ list: [WindowEntry], firstBelowOverlay: Int = 1
    ) -> [DimCutout] {
        DimCutout.all(
            on: screen ?? ultrawide, in: list, firstBelowOverlay: firstBelowOverlay,
            undimmedPIDs: [undimmedPID], ignoring: ownPID, cornerRadius: 10)
    }

    @Test func onlyUndimmedAppsBelowTheOverlay() {
        let list = [window(1), window(2), window(3, pid: undimmedPID)]
        #expect(cutouts(list).map(\.windowID) == [3])
        #expect(cutouts(list, firstBelowOverlay: 3).isEmpty)
    }

    @Test func aWindowAboveTheOverlayNeedsNone() {
        let list = [window(1, pid: undimmedPID), window(2)]
        #expect(cutouts(list).isEmpty)
    }

    @Test func nothingFocusedPutsTheTopWindowBelowTheOverlay() {
        let list = [window(1, pid: undimmedPID), window(2)]
        #expect(cutouts(list, firstBelowOverlay: 0).map(\.windowID) == [1])
    }

    @Test func coveredByTheWindowsBetweenItAndTheOverlay() {
        let list = [window(1, x: 0), window(2, x: 300), window(3, pid: undimmedPID, x: 600)]
        #expect(cutouts(list).first?.coveredBy.map(\.bounds) == [list[1].bounds])
    }

    @Test func skipsOwnFloatingHiddenAndTinyWindows() {
        let list = [
            window(1),
            window(2, pid: ownPID),
            WindowEntry(
                id: 3, pid: 1, alpha: 0, bounds: CGRect(x: 0, y: 0, width: 900, height: 900)),
            WindowEntry(id: 4, pid: 1, bounds: CGRect(x: 0, y: 0, width: 40, height: 900)),
            window(5, pid: undimmedPID),
            WindowEntry(
                id: 6, pid: undimmedPID, alpha: 0,
                bounds: CGRect(x: 0, y: 0, width: 900, height: 900)
            ),
        ]
        let only = cutouts(list)
        #expect(only.map(\.windowID) == [5])
        #expect(only.first?.coveredBy.isEmpty == true)
    }

    @Test func onEveryScreenTheWindowReaches() {
        let spanning = WindowEntry(
            id: 2, pid: undimmedPID, bounds: CGRect(x: 2000, y: 1200, width: 800, height: 600))
        let list = [window(1), spanning, window(3, pid: undimmedPID)]
        #expect(cutouts(on: ultrawide, list).map(\.windowID) == [2, 3])
        #expect(cutouts(on: laptop, list).map(\.windowID) == [2])
    }

    @Test func dimmedAreaIsTheWholeScreenWithoutCutouts() {
        let area = DimCutout.dimmedArea(of: laptop, leaving: [])
        #expect(area.boundingBox == CGRect(x: 0, y: 0, width: 2056, height: 1329))
    }

    @Test func dimmedAreaLeavesTheWindowOpenInLocalCoordinates() {
        // Quartz, y down: on the laptop screen below the ultrawide.
        let bounds = CGRect(x: 2000, y: 1500, width: 800, height: 600)
        let cutout = DimCutout(
            windowID: 1, outline: .init(bounds: bounds, cornerRadius: 10), coveredBy: [])
        let area = DimCutout.dimmedArea(of: laptop, leaving: [cutout])
        // 106 in from the screen's left, 60 down from its top: y up is 1329 - 60.
        #expect(!area.contains(CGPoint(x: 110, y: 1260)))
        #expect(!area.contains(CGPoint(x: 900, y: 670)))
        #expect(area.contains(CGPoint(x: 100, y: 1260)))
        #expect(area.contains(CGPoint(x: 110, y: 1275)))
        #expect(area.contains(CGPoint(x: 110, y: 660)))
        // The rounded corner stays dimmed, just inside it does not.
        #expect(area.contains(CGPoint(x: 107, y: 1268)))
        #expect(!area.contains(CGPoint(x: 112, y: 1264)))
    }

    @Test func dimmedAreaKeepsTheWindowsAboveDimmed() {
        let bounds = CGRect(x: 100, y: 100, width: 800, height: 600)
        let above = CGRect(x: 500, y: 300, width: 800, height: 600)
        let cutout = DimCutout(
            windowID: 1, outline: .init(bounds: bounds, cornerRadius: 0),
            coveredBy: [.init(bounds: above, cornerRadius: 0)])
        let area = DimCutout.dimmedArea(of: ultrawide, leaving: [cutout])
        #expect(!area.contains(CGPoint(x: 200, y: 1440 - 200)))
        #expect(area.contains(CGPoint(x: 600, y: 1440 - 400)))
        #expect(area.contains(CGPoint(x: 1000, y: 1440 - 400)))
    }

    @Test func dimmedAreaLeavesOverlappingCutoutsOpen() {
        let front = CGRect(x: 100, y: 100, width: 800, height: 600)
        let back = CGRect(x: 500, y: 300, width: 800, height: 600)
        let outlineFront = DimCutout.Outline(bounds: front, cornerRadius: 0)
        let outlineBack = DimCutout.Outline(bounds: back, cornerRadius: 0)
        let area = DimCutout.dimmedArea(
            of: ultrawide,
            leaving: [
                DimCutout(windowID: 1, outline: outlineFront, coveredBy: []),
                DimCutout(windowID: 2, outline: outlineBack, coveredBy: [outlineFront]),
            ])
        for point in [
            CGPoint(x: 200, y: 1240), CGPoint(x: 600, y: 1040), CGPoint(x: 1000, y: 1040),
        ] {
            #expect(!area.contains(point))
        }
        #expect(area.contains(CGPoint(x: 2000, y: 700)))
    }

    @Test func outlinesBelowTheOverlayAreTheNormalWindowsOnTheScreen() {
        let list = [
            window(1), window(2, pid: ownPID), window(3, x: 1000),
            WindowEntry(id: 4, pid: 1, bounds: CGRect(x: 0, y: 0, width: 40, height: 900)),
            window(5, y: 2000),
        ]
        let outlines = DimCutout.outlinesBelowOverlay(
            on: ultrawide, in: list, firstBelowOverlay: 1, ignoring: ownPID, cornerRadius: 10)
        #expect(outlines == [.init(bounds: list[2].bounds, cornerRadius: 10)])
    }

    @Test func dimmedAreaOnlyOverWindowsLeavesTheDesktopBetweenThem() {
        let left = DimCutout.Outline(
            bounds: CGRect(x: 100, y: 100, width: 800, height: 600), cornerRadius: 0)
        let right = DimCutout.Outline(
            bounds: CGRect(x: 1000, y: 100, width: 800, height: 600), cornerRadius: 0)
        let behindRight = DimCutout.Outline(
            bounds: CGRect(x: 1500, y: 300, width: 800, height: 600), cornerRadius: 0)
        let area = DimCutout.dimmedArea(
            of: ultrawide, onlyOver: [left, right, behindRight],
            leaving: [DimCutout(windowID: 3, outline: behindRight, coveredBy: [left, right])])
        // y up: 1440 - y.
        #expect(area.contains(CGPoint(x: 200, y: 1240)))
        #expect(area.contains(CGPoint(x: 1600, y: 1040)))
        #expect(!area.contains(CGPoint(x: 950, y: 1240)))
        #expect(!area.contains(CGPoint(x: 3000, y: 700)))
        #expect(!area.contains(CGPoint(x: 2000, y: 700)))
    }

    @Test func dimmedAreaOverNoWindowsIsEmpty() {
        #expect(DimCutout.dimmedArea(of: ultrawide, onlyOver: [], leaving: []).isEmpty)
    }
}
