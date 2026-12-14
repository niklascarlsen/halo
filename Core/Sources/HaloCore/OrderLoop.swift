import CoreGraphics

/// Tells when Halo keeps ordering one of its windows while no other window changes: the window
/// server puts it elsewhere each time, for good. See docs/testing.md, "Order loops".
public struct OrderLoop: Sendable {
    /// Looks in a row: 2.5 s at the idle rate of four looks a second.
    public static let limit = 10

    private var others: [WindowEntry]?
    private var counts: [CGWindowID: Int] = [:]

    public init() {}

    /// `others` are other apps' windows, `ordered` Halo's windows ordered since the last look.
    /// Returns each looping window once per loop.
    public mutating func look(others: [WindowEntry], ordered: Set<CGWindowID>) -> Set<CGWindowID> {
        defer { self.others = others }
        guard others == self.others else {
            counts = [:]
            return []
        }
        counts = counts.filter { ordered.contains($0.key) }
        var looping: Set<CGWindowID> = []
        for id in ordered {
            let count = counts[id, default: 0] + 1
            counts[id] = count
            if count == Self.limit { looping.insert(id) }
        }
        return looping
    }
}
