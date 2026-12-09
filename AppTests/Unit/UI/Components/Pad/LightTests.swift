import Foundation
import Testing

/// What the pad decides about a dot's light. An `Animation` will not reveal its curve, so only the
/// instant the fall begins is pinned.
@Suite @MainActor struct LightTests {
    /// The dot is midway to grey exactly as taps stop being accepted. Written against the fade's
    /// own length, so tuning it moves the light rather than this test.
    @Test func theLightStartsDyingHalfAFadeBeforeTheClose() {
        let closes = Date()

        let starts = Pad.Dot.Light.dimStarts(before: closes)

        // Loosely, because a `Date` carries a shade less precision than the interval put into it.
        #expect(abs(closes.timeIntervalSince(starts) - Pad.Dot.Light.dim / 2) < 1e-6)
    }

    /// A dot that lands guarded is grey from its first frame, never the accent fading out.
    @Test func aDotIsBornWithTheLightItHasNow() {
        let now = Date()

        #expect(!Pad.Dot.Light.out.isOn(at: now))
        #expect(Pad.Dot.Light.on.isOn(at: now))
        #expect(Pad.Dot.Light.until(now + 1).isOn(at: now))
        #expect(!Pad.Dot.Light.until(now).isOn(at: now))
    }

    @Test func aLightHeldStaysOnAtLeastUntilTheEnd() {
        let end = Date()

        #expect(Pad.Dot.Light.on.held(until: end) == .on)
        #expect(Pad.Dot.Light.out.held(until: end) == .until(end))
        #expect(Pad.Dot.Light.until(end - 1).held(until: end) == .until(end))
        #expect(Pad.Dot.Light.until(end + 1).held(until: end) == .until(end + 1))
    }
}
