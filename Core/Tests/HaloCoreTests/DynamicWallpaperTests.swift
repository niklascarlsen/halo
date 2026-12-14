import Testing

@testable import HaloCore

struct DynamicWallpaperTests {
    let anySun = SunPosition(altitude: 0, azimuth: 0)

    /// The layout of macOS's Big Sur wallpaper, whose altitudes are partly stored as strings.
    func bigSur() throws -> DynamicWallpaper {
        let items: [[String: Any]] = [
            ["a": 10, "z": 100, "i": 0], ["a": "-25", "z": 70, "i": 1],
            ["a": 25, "z": 110, "i": 4], ["a": 25, "z": 250, "i": 4],
            ["a": 10, "z": 260, "i": 5], ["a": "-25", "z": 290, "i": 1],
        ]
        return try #require(
            DynamicWallpaper(tag: "solar", plist: ["ap": ["l": 0, "d": 1], "si": items]))
    }

    @Test func appearancePicksLightOrDark() throws {
        let wallpaper = try #require(DynamicWallpaper(tag: "apr", plist: ["l": 0, "d": 1]))
        #expect(
            wallpaper.pictureIndex(style: .dynamic, isDark: true, sun: anySun, dayFraction: 0) == 1)
        #expect(
            wallpaper.pictureIndex(style: .automatic, isDark: false, sun: anySun, dayFraction: 0)
                == 0)
    }

    @Test func solarPicksThePictureNearestTheSun() throws {
        let wallpaper = try bigSur()
        // Shortly after an October noon in Stockholm macOS shows picture 4.
        let noon = SunPosition(altitude: 20, azimuth: 185)
        #expect(
            wallpaper.pictureIndex(style: .dynamic, isDark: true, sun: noon, dayFraction: 0.5) == 4)
        let night = SunPosition(altitude: -40, azimuth: 0)
        #expect(
            wallpaper.pictureIndex(style: .dynamic, isDark: false, sun: night, dayFraction: 0) == 1)
    }

    @Test func stillAndAutomaticStylesIgnoreTheSun() throws {
        let wallpaper = try bigSur()
        let noon = SunPosition(altitude: 20, azimuth: 185)
        #expect(
            wallpaper.pictureIndex(style: .lightStill, isDark: true, sun: noon, dayFraction: 0.5)
                == 0)
        #expect(
            wallpaper.pictureIndex(style: .darkStill, isDark: false, sun: noon, dayFraction: 0.5)
                == 1)
        #expect(
            wallpaper.pictureIndex(style: .automatic, isDark: true, sun: noon, dayFraction: 0.5)
                == 1)
    }

    @Test func timeOfDayPicksTheLatestStartedPicture() throws {
        let items: [[String: Any]] = [
            ["t": 0.75, "i": 2], ["t": 0.25, "i": 0], ["t": 0.5, "i": 1],
        ]
        let wallpaper = try #require(DynamicWallpaper(tag: "h24", plist: ["ti": items]))
        #expect(
            wallpaper.pictureIndex(style: .dynamic, isDark: false, sun: anySun, dayFraction: 0.3)
                == 0)
        #expect(
            wallpaper.pictureIndex(style: .dynamic, isDark: false, sun: anySun, dayFraction: 0.8)
                == 2)
        // Before the first picture of the day, the last one of the day before still shows.
        #expect(
            wallpaper.pictureIndex(style: .dynamic, isDark: false, sun: anySun, dayFraction: 0.1)
                == 2)
    }

    @Test func readsStyleIDs() {
        #expect(DynamicWallpaper.Style(id: "light") == .lightStill)
        #expect(DynamicWallpaper.Style(id: "dark") == .darkStill)
        #expect(DynamicWallpaper.Style(id: "automatic") == .automatic)
        #expect(DynamicWallpaper.Style(id: "dynamic") == .dynamic)
        #expect(DynamicWallpaper.Style(id: nil) == .dynamic)
    }

    @Test func rejectsUnknownOrEmptyData() {
        #expect(DynamicWallpaper(tag: "xyz", plist: ["l": 0, "d": 1]) == nil)
        #expect(DynamicWallpaper(tag: "solar", plist: ["si": [[String: Any]]()]) == nil)
        #expect(DynamicWallpaper(tag: "apr", plist: "not a dictionary") == nil)
    }
}
