import Foundation
import Testing

@testable import HaloCore

struct SunPositionTests {
    let stockholm = Coordinate(latitude: 59.33, longitude: 18.05)

    func date(_ text: String) -> Date {
        ISO8601DateFormatter().date(from: text)!
    }

    @Test func middayAtTheEquinoxIsDueSouth() {
        // Solar noon in Stockholm is about 10:59 UTC around 20 March.
        let sun = SunPosition(at: date("2026-03-20T10:59:00Z"), from: stockholm)
        #expect(abs(sun.altitude - (90 - 59.33)) < 1.5)
        #expect(abs(sun.azimuth - 180) < 2)
    }

    @Test func middayAtMidsummerIsHigh() {
        let sun = SunPosition(at: date("2026-06-21T10:58:00Z"), from: stockholm)
        #expect(abs(sun.altitude - (90 - 59.33 + 23.44)) < 1.5)
    }

    @Test func midnightInWinterIsFarBelowTheHorizon() {
        let sun = SunPosition(at: date("2026-12-21T23:00:00Z"), from: stockholm)
        #expect(sun.altitude < -40)
        #expect(sun.azimuth < 30 || sun.azimuth > 330)
    }

    @Test func morningSunIsInTheEast() {
        let sun = SunPosition(at: date("2026-03-20T06:00:00Z"), from: stockholm)
        #expect(sun.azimuth > 60 && sun.azimuth < 120)
    }

    @Test func measuresAnglesInTheSky() {
        let east = SunPosition(altitude: 0, azimuth: 90)
        #expect(abs(east.angle(to: SunPosition(altitude: 0, azimuth: 180)) - 90) < 1e-9)
        #expect(abs(east.angle(to: SunPosition(altitude: 90, azimuth: 0)) - 90) < 1e-9)
    }
}
