import CoreGraphics
import Testing

@testable import HaloCore

struct OrderLoopTests {
    let windowAndChild = [
        WindowEntry(id: 6991, pid: 7, bounds: CGRect(x: 0, y: 0, width: 800, height: 600)),
        WindowEntry(id: 6987, pid: 7, bounds: CGRect(x: 0, y: 0, width: 800, height: 600)),
    ]

    /// Every look at the list from the first, with the given windows ordered after each.
    func looks(_ count: Int, others: (Int) -> [WindowEntry], ordered: Set<CGWindowID>)
        -> [Set<CGWindowID>]
    {
        var loop = OrderLoop()
        return (0..<count).map { loop.look(others: others($0), ordered: ordered) }
    }

    @Test func theSameOrderOverAndOverWithNothingElseChangingIsALoop() {
        // A window covered by a child window: the overlay is ordered every look, the list unchanged.
        let found = looks(30, others: { _ in windowAndChild }, ordered: [8027])
        #expect(found.firstIndex { !$0.isEmpty } == 10)
        #expect(found[10] == [8027])
        #expect(found.filter { !$0.isEmpty }.count == 1)
    }

    @Test func followingAMovingWindowIsNoLoop() {
        let found = looks(
            30,
            others: { look in
                [WindowEntry(id: 1, pid: 7, bounds: CGRect(x: look, y: 0, width: 800, height: 600))]
            }, ordered: [8025])
        #expect(found.allSatisfy { $0.isEmpty })
    }

    @Test func aWindowLeftInPlaceForALookStartsOver() {
        var loop = OrderLoop()
        for look in 0..<30 {
            let ordered: Set<CGWindowID> = look % 9 == 8 ? [] : [8027]
            #expect(loop.look(others: windowAndChild, ordered: ordered).isEmpty)
        }
    }

    @Test func aLoopEndedAndBegunAgainIsReportedAgain() {
        var loop = OrderLoop()
        var reports = 0
        for look in 0..<40 {
            let ordered: Set<CGWindowID> = look == 20 ? [] : [8027]
            reports += loop.look(others: windowAndChild, ordered: ordered).count
        }
        #expect(reports == 2)
    }
}
