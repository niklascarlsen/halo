/// A place on Earth, in degrees: north and east positive.
public struct Coordinate: Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// A time zone's place in the tz database's `zone.tab` (ISO 6709), which macOS uses for
    /// solar wallpapers without Location Services.
    public static func of(timeZone identifier: String, zoneTab: String) -> Coordinate? {
        for line in zoneTab.split(separator: "\n") where !line.hasPrefix("#") {
            let fields = line.split(separator: "\t")
            guard fields.count >= 3, fields[2] == identifier else { continue }
            return parse(iso6709: String(fields[1]))
        }
        return nil
    }

    static func parse(iso6709 text: String) -> Coordinate? {
        // The longitude starts at the second sign.
        guard let split = text.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }),
            let latitude = degrees(text[..<split], degreeDigits: 2),
            let longitude = degrees(text[split...], degreeDigits: 3)
        else { return nil }
        return Coordinate(latitude: latitude, longitude: longitude)
    }

    private static func degrees(_ text: Substring, degreeDigits: Int) -> Double? {
        guard let sign = text.first, sign == "+" || sign == "-" else { return nil }
        let digits = Array(text.dropFirst())
        guard [degreeDigits + 2, degreeDigits + 4].contains(digits.count),
            digits.allSatisfy(\.isNumber)
        else { return nil }
        func number(_ range: Range<Int>) -> Double { Double(String(digits[range])) ?? 0 }
        var value = number(0..<degreeDigits) + number(degreeDigits..<degreeDigits + 2) / 60
        if digits.count == degreeDigits + 4 {
            value += number(degreeDigits + 2..<degreeDigits + 4) / 3600
        }
        return sign == "-" ? -value : value
    }
}
