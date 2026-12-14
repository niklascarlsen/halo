import Foundation

/// Where the sun is in the sky, in degrees: altitude above the horizon, azimuth clockwise
/// from north. Low-precision formulas (about a degree), plenty for picking a wallpaper.
public struct SunPosition: Equatable, Sendable {
    public let altitude: Double
    public let azimuth: Double

    public init(altitude: Double, azimuth: Double) {
        self.altitude = altitude
        self.azimuth = azimuth
    }

    public init(at date: Date, from place: Coordinate) {
        // Days since the J2000 epoch.
        let days = date.timeIntervalSince1970 / 86400 + 2_440_587.5 - 2_451_545
        let meanLongitude = 280.460 + 0.985_647_4 * days
        let meanAnomaly = radians(357.528 + 0.985_600_3 * days)
        let eclipticLongitude = radians(
            meanLongitude + 1.915 * sin(meanAnomaly) + 0.020 * sin(2 * meanAnomaly))
        let obliquity = radians(23.439 - 0.000_000_4 * days)
        let rightAscension = atan2(
            cos(obliquity) * sin(eclipticLongitude), cos(eclipticLongitude))
        let declination = asin(sin(obliquity) * sin(eclipticLongitude))
        let siderealTime = radians(280.460_618_37 + 360.985_647_366_29 * days + place.longitude)
        let hourAngle = siderealTime - rightAscension
        let latitude = radians(place.latitude)

        let altitude = asin(
            sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hourAngle))
        let azimuth = atan2(
            sin(hourAngle), cos(hourAngle) * sin(latitude) - tan(declination) * cos(latitude))
        self.init(
            altitude: degrees(altitude),
            azimuth: (degrees(azimuth) + 180).truncatingRemainder(dividingBy: 360))
    }

    public func angle(to other: SunPosition) -> Double {
        let a1 = radians(altitude)
        let a2 = radians(other.altitude)
        let cosine =
            sin(a1) * sin(a2) + cos(a1) * cos(a2) * cos(radians(azimuth - other.azimuth))
        return degrees(acos(min(max(cosine, -1), 1)))
    }
}

private func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
private func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
