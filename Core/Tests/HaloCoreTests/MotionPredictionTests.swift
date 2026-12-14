import CoreGraphics
import Testing

@testable import HaloCore

struct MotionPredictionTests {
    let frame = CGRect(x: 100, y: 100, width: 400, height: 300)
    let refresh = 0.016

    /// The window seen at `frames`, one refresh apart, and where its backing goes at the
    /// last look, with the lead and lag of one refresh, a band of 12 and a resting inset of 1.
    func placement(_ frames: [CGRect], lookingAgainAfter extra: Double = 0)
        -> MotionPrediction.Placement?
    {
        var motion = MotionPrediction()
        for (index, frame) in frames.enumerated() {
            motion.observe(frame, at: Double(index) * refresh)
        }
        return motion.placement(
            at: Double(frames.count - 1) * refresh + extra, lead: refresh, lag: refresh,
            band: 12, restingInset: 1)
    }

    @Test func standingStillRests() {
        let still = placement([frame, frame, frame])
        #expect(still == .init(frame: frame, insets: EdgeInsets(all: 1), isMoving: false))
    }

    @Test func nothingBeforeTheFirstLook() {
        #expect(
            MotionPrediction().placement(at: 0, lead: 0.016, lag: 0.016, band: 12, restingInset: 1)
                == nil)
    }

    @Test func movingContinuesForTheLead() {
        let moving = placement([frame, frame.offsetBy(dx: 8, dy: -4)])
        // Right edge and top edge lead outward, the others inward and twice as far.
        #expect(moving?.frame == CGRect(x: 124, y: 92, width: 392, height: 296))
        #expect(moving?.isMoving == true)
    }

    @Test func edgesAheadKeepFurtherInAtSpeed() {
        let moving = placement([frame, frame.offsetBy(dx: 8, dy: -4)])
        // Each edge ahead keeps the band plus how far it goes in a refresh.
        #expect(moving?.insets == EdgeInsets(top: 16, left: 12, bottom: 12, right: 20))
    }

    @Test func fastMotionCapsOnlyTheLeadingEdge() {
        // Moving right fast: the left edge trails and leads fully, the right edge is capped,
        // and its content keeps the cap and the whole step in, inside the window it left.
        let moving = placement([frame, frame.offsetBy(dx: 60, dy: 0)])
        #expect(moving?.frame.minX == 280)
        #expect(moving?.frame.maxX == 572)
        #expect(moving?.insets.right == 72)
        #expect(moving!.frame.maxX - moving!.insets.right <= 500)
    }

    @Test func fastUpwardMotionCapsTheTopEdge() {
        // Quartz y grows downward, so moving up shrinks minY: the top edge leads outward.
        let moving = placement([frame, frame.offsetBy(dx: 0, dy: -50)])
        #expect(moving?.frame.minY == 38)
        #expect(moving?.frame.maxY == 250)
        #expect(moving?.insets == EdgeInsets(top: 62, left: 12, bottom: 12, right: 12))
    }

    @Test func shrinkingLeadsFullyAndGrowingIsCapped() {
        let shrinking = placement([frame, CGRect(x: 100, y: 100, width: 370, height: 300)])
        #expect(shrinking?.frame == CGRect(x: 100, y: 100, width: 310, height: 300))
        #expect(shrinking?.insets == EdgeInsets(all: 12))
        let growing = placement([frame, CGRect(x: 100, y: 100, width: 430, height: 300)])
        #expect(growing?.frame == CGRect(x: 100, y: 100, width: 442, height: 300))
        #expect(growing?.insets.right == 42)
    }

    @Test func aRepeatedFrameIsNoStop() {
        let moved = frame.offsetBy(dx: 8, dy: 0)
        let repeated = placement([frame, moved, moved])
        #expect(repeated == placement([frame, moved]))
    }

    @Test func speedSpansTheRepeatedFrames() {
        // 16 points over two refreshes: 8 per refresh, as without the repeat.
        let first = frame.offsetBy(dx: 8, dy: 0)
        let next = placement([frame, first, first, first.offsetBy(dx: 16, dy: 0)])
        #expect(next?.insets.right == 20)
    }

    @Test func restsAfterKeepingStill() {
        let moved = frame.offsetBy(dx: 8, dy: 0)
        let justBefore = placement([frame, moved], lookingAgainAfter: 0.049)
        #expect(justBefore?.isMoving == true)
        let after = placement(
            [frame, moved], lookingAgainAfter: MotionPrediction.restDelay + 0.001)
        #expect(after == .init(frame: moved, insets: EdgeInsets(all: 1), isMoving: false))
    }

    @Test func aMoveFromRestTakesTheTimeSinceTheLastLook() {
        // Still for a second, then one step: 8 points in one refresh, not in a second.
        var motion = MotionPrediction()
        motion.observe(frame, at: 0)
        motion.observe(frame, at: 1)
        motion.observe(frame.offsetBy(dx: 8, dy: 0), at: 1.016)
        let moving = motion.placement(at: 1.016, lead: 0.016, lag: 0.016, band: 12, restingInset: 1)
        #expect(moving?.insets.right == 20)
    }

    @Test func settlingRestsAtOnce() {
        var motion = MotionPrediction()
        motion.observe(frame, at: 0)
        motion.observe(frame.offsetBy(dx: 300, dy: 0), at: 0.016)
        motion.settle()
        #expect(!motion.isMoving(at: 0.016))
        #expect(motion.changedAt == -.infinity)
    }
}
