/// Dim intensity (0 to 1) in fixed steps, shared by the menu and the hotkeys.
public enum DimLevel {
    public static let stepCount = 20
    public static let step = 1 / Double(stepCount)

    /// Snaps a value set some other way, such as an older default, onto the grid.
    public static func nearestStep(of intensity: Double) -> Int {
        Int((intensity / step).rounded())
    }

    public static func intensity(atStep index: Int) -> Double {
        // Dividing keeps values like 0.15 exact; multiplying by `step` would not.
        Double(min(max(index, 0), stepCount)) / Double(stepCount)
    }

    public static func adjusted(_ intensity: Double, bySteps steps: Int) -> Double {
        self.intensity(atStep: nearestStep(of: intensity) + steps)
    }

    public static func percent(_ intensity: Double) -> Int {
        Int((intensity * 100).rounded())
    }
}
