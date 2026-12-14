import Testing

@testable import HaloCore

struct CoordinateTests {
    let zoneTab = """
        # comment\tline
        SE\t+5920+01803\tEurope/Stockholm
        US\t+404251-0740023\tAmerica/New_York\tEastern (most areas)
        """

    @Test func readsMinutePrecision() throws {
        let stockholm = try #require(Coordinate.of(timeZone: "Europe/Stockholm", zoneTab: zoneTab))
        #expect(abs(stockholm.latitude - (59 + 20.0 / 60)) < 1e-9)
        #expect(abs(stockholm.longitude - (18 + 3.0 / 60)) < 1e-9)
    }

    @Test func readsSecondPrecisionAndWestLongitudes() throws {
        let newYork = try #require(Coordinate.of(timeZone: "America/New_York", zoneTab: zoneTab))
        #expect(abs(newYork.latitude - (40 + 42.0 / 60 + 51.0 / 3600)) < 1e-9)
        #expect(abs(newYork.longitude + (74 + 0.0 / 60 + 23.0 / 3600)) < 1e-9)
    }

    @Test func unknownZoneIsNil() {
        #expect(Coordinate.of(timeZone: "Mars/Olympus", zoneTab: zoneTab) == nil)
        #expect(Coordinate.parse(iso6709: "+59x0+01803") == nil)
    }
}
