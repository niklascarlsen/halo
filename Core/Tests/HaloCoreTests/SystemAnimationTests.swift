import CoreGraphics
import Testing

@testable import HaloCore

struct SystemAnimationTests {
    let window = CGRect(x: 2179, y: 264, width: 820, height: 500)

    func mayBegin(
        to frame: CGRect, after last: CGRect? = nil, isMouseDown: Bool = false,
        isMovedByApp: Bool = false
    ) -> Bool {
        SystemAnimation.mayBegin(
            from: window, last: last ?? window, to: frame, isMouseDown: isMouseDown,
            isMovedByApp: isMovedByApp)
    }

    @Test func flyingIntoTheDockPullsTheWindowDownThenTheSidesIn() {
        // Frames Halo's window list reported while a WezTerm window was minimized.
        let barely = CGRect(x: 2179, y: 264, width: 820, height: 501)
        let pulledDown = CGRect(x: 2179, y: 279, width: 820, height: 501)
        let sidesIn = CGRect(x: 2231.9, y: 559.8, width: 760.4, height: 484.2)
        #expect(!mayBegin(to: barely))
        #expect(mayBegin(to: pulledDown, after: barely))
        #expect(mayBegin(to: sidesIn, after: pulledDown))
    }

    @Test func aTallWindowMayFirstChangeOnlyAlongItsBottom() {
        let tall = CGRect(x: 1303, y: 46, width: 2514, height: 1348)
        let stretched = CGRect(x: 1303, y: 46, width: 2514, height: 1390)
        #expect(
            SystemAnimation.mayBegin(
                from: tall, last: tall, to: stretched, isMouseDown: false, isMovedByApp: false))
    }

    @Test func draggingDownStartsWithTheMouse() {
        let down = window.offsetBy(dx: 0, dy: 15)
        #expect(!mayBegin(to: down, isMouseDown: true))
        // The window list repeats the drag's last frames once the mouse is up.
        #expect(!mayBegin(to: down.offsetBy(dx: 0, dy: 3), after: down))
    }

    @Test func comingBackFromTheDockMovesEveryEdge() {
        let first = CGRect(x: 2701.9, y: 1073.2, width: 239.1, height: 451)
        #expect(mayBegin(to: first))
    }

    @Test func draggingKeepsTheSize() {
        #expect(!mayBegin(to: window.offsetBy(dx: 40, dy: -25), isMouseDown: true))
    }

    @Test func resizingByTheTopEdgeTakesTheMouse() {
        let taller = CGRect(x: 2179, y: 234, width: 820, height: 530)
        #expect(!mayBegin(to: taller, isMouseDown: true))
    }

    @Test func resizingByACornerKeepsTheOppositeEdges() {
        let corner = CGRect(x: 2149, y: 234, width: 850, height: 530)
        #expect(!mayBegin(to: corner, isMouseDown: true))
    }

    @Test func appsReportResizingTheirWindows() {
        let largerFont = CGRect(x: 2179, y: 264, width: 900, height: 560)
        #expect(!mayBegin(to: largerFont, isMovedByApp: true))
        let snapped = CGRect(x: 0, y: 25, width: 2560, height: 1415)
        #expect(!mayBegin(to: snapped, isMovedByApp: true))
    }

    @Test func roundingIsNoMove() {
        let rounded = CGRect(x: 2180.1, y: 265.1, width: 820, height: 500)
        #expect(!mayBegin(to: rounded))
    }

    @Test func landsExactlyWhereItWas() {
        let close = CGRect(x: 2179, y: 264, width: 820, height: 501)
        #expect(!SystemAnimation.hasLanded(close, at: window))
        let landed = CGRect(x: 2179, y: 264, width: 820, height: 499.6)
        #expect(SystemAnimation.hasLanded(landed, at: window))
    }
}
