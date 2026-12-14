import Testing

@testable import HaloCore

struct DimLevelTests {
    @Test func stepsInFivePercent() {
        #expect(DimLevel.adjusted(0.20, bySteps: 1) == 0.25)
        #expect(DimLevel.adjusted(0.20, bySteps: -1) == 0.15)
    }

    @Test func snapsOffGridValuesFirst() {
        #expect(DimLevel.adjusted(0.08, bySteps: 1) == 0.15)
        #expect(DimLevel.nearestStep(of: 0.08) == 2)
    }

    @Test func staysWithinZeroAndOne() {
        #expect(DimLevel.adjusted(0, bySteps: -1) == 0)
        #expect(DimLevel.adjusted(1, bySteps: 1) == 1)
    }

    @Test func showsWholePercent() {
        #expect(DimLevel.percent(0.15) == 15)
        #expect(DimLevel.percent(DimLevel.intensity(atStep: 7)) == 35)
    }
}
