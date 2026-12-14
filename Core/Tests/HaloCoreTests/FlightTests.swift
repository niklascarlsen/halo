import CoreGraphics
import Testing

@testable import HaloCore

struct FlightTests {
    let window = CGRect(x: 1303, y: 46, width: 2514, height: 1348)
    let warped = CGRect(x: 1600, y: 600, width: 1200, height: 840)

    /// The answers of `flight.isOver` for `looks` taken in turn: listed frame, last change, now.
    func answers(_ flight: Flight, _ looks: [(CGRect, Double, Double)], leavingAfter: Int? = nil)
        -> [Bool]
    {
        var flight = flight
        var result: [Bool] = []
        for (index, look) in looks.enumerated() {
            result.append(flight.isOver(listed: look.0, lastChange: look.1, at: look.2))
            if index == leavingAfter { flight.leave() }
        }
        return result
    }

    @Test func overOnlyOnceTheWarpIsDoneAfterLanding() {
        let looks = [
            (warped, 0.1, 0.1), (warped, 2.0, 2.0), (window, 2.4, 2.4), (window, 2.4, 2.5),
            (window, 2.4, 2.4 + Flight.landingTime),
        ]
        #expect(
            answers(Flight(from: window, at: 0), looks, leavingAfter: 0)
                == [false, false, false, false, true])
    }

    @Test func overOnceAtRestElsewhere() {
        let looks = [(warped, 0.2, 0.25), (warped, 0.2, 0.2 + Flight.settleTime + 0.01)]
        #expect(answers(Flight(from: window, at: 0), looks) == [false, true])
    }

    @Test func aShortcutFlightWaitsForTheWarpInsideTheFrame() {
        // A large window is warped inside its frame at first: the list shows no change.
        let looks = [(window, -5.0, 0.3), (warped, 0.4, 0.4), (warped, 3.0, 3.0)]
        #expect(
            answers(Flight(from: window, at: 0, byShortcut: true), looks, leavingAfter: 1)
                == [false, false, false])
    }

    @Test func aShortcutWithoutAFlightEnds() {
        let looks = [(window, -5.0, 0.5), (window, -5.0, Flight.shortcutWait + 0.01)]
        #expect(answers(Flight(from: window, at: 0, byShortcut: true), looks) == [false, true])
    }
}
