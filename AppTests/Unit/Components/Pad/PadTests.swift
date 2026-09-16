import Foundation
import Testing

/// What the pad decides about its own light. The fall from blue to grey is one Core Animation
/// easing a test cannot read, so only the instant it begins is pinned.
@Suite @MainActor struct PadTests {
    /// The dot is midway to grey exactly as taps stop being accepted. Written against the fade's
    /// own length, so tuning it moves the light rather than this test.
    @Test func theLightStartsDyingHalfAFadeBeforeTheClose() {
        let closes = Date()

        let starts = Pad.dimStarts(before: closes)

        // Loosely, because a `Date` carries a shade less precision than the interval put into it.
        #expect(abs(closes.timeIntervalSince(starts) - Pad.membershipFades / 2) < 1e-6)
    }

    /// A dot still arriving as it begins to die makes a refused tap unreadable. Tap length is a
    /// slider and the fade is not, so this checks against the shortest window the slider allows.
    @Test func aDotFinishesArrivingInsideTheShortestTapWindow() {
        let shortest = TapThreshold.durationCap.scale.range.lowerBound / 1000

        #expect(Pad.fadeIn <= shortest)
    }

    @Test func aTapIsDrawnForAsLongAsItIsAcknowledgedAndThenTheFade() {
        #expect(Pad.drawsTapFor == Pad.acknowledgesTapFor + Pad.fadeOut)
    }
}
