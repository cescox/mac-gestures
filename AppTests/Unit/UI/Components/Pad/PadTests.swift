import Foundation
import Testing

/// What the pad decides about its own light. A test cannot read a curve, so what is pinned is
/// the one figure the pad chooses: the instant the fall from blue to grey begins.
@Suite @MainActor struct PadTests {
    /// The dot is midway to grey exactly as taps stop being accepted. Written against the fade's
    /// own length, so tuning it moves the light rather than this test.
    @Test func theLightStartsDyingHalfAFadeBeforeTheClose() {
        let closes = Date()

        let starts = Pad.dimStarts(before: closes)

        // Loosely, because a `Date` carries a shade less precision than the interval put into it.
        #expect(abs(closes.timeIntervalSince(starts) - Pad.dim / 2) < 1e-6)
    }

    /// A dot still arriving as it begins to die makes a refused tap unreadable. Tap length is a
    /// slider and the fade is not, so this checks against the shortest window the slider allows.
    @Test func aDotFinishesArrivingInsideTheShortestTapWindow() {
        let shortest = ThresholdSlider.tapWindow.scale.range.lowerBound / 1000

        #expect(Pad.arrival <= shortest)
    }

    /// A `Point` is a share of an axis and the pad is wider than tall, so the stage hands a script
    /// two reaches that come to the same distance on the glass.
    @Test func aTravelReachesAsFarUpThePadAsAcross() {
        let glass = Pad.Glass.full
        let reach = glass.stage(fingers: 3, spacing: 1, thumbDrop: 0, reach: 0.25).reach

        let across = reach.across * glass.size.width
        let up = reach.up * glass.size.height

        #expect(abs(across - up) < 1e-9)
    }
}
