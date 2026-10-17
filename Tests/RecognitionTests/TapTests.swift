import Testing

import Recognition

/// The tap: a stroke that stayed inside the drift and ended inside its tap window, published at the
/// last lift and fired as a gesture once the multi-tap interval has passed.
@Suite struct TapTests {
    /// Fingers landing 12 ms apart and lifting 9 ms apart, on a clear trackpad: published at the
    /// last lift, fired a multi-tap interval later.
    @Test func threeFingersLandingAndLiftingTogetherAreOneTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: Position(x: 20, y: 20))
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2, at: Position(x: 30, y: 20))
        _ = recogniser.read(stream.report(), at: 0.006)
        stream.lands(3, at: Position(x: 40, y: 20))
        _ = recogniser.read(stream.report(), at: 0.012)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.070)
        stream.lifts(2)
        _ = recogniser.read(stream.report(), at: 0.076)
        stream.lifts(3)
        let settled = recogniser.read(stream.report(), at: 0.079)

        #expect(settled.tapped.map(\.fingers) == [3])
        #expect(settled.instants == [0.079])

        let fires = Instant(0.079) + Thresholds.shippedMultiTapInterval
        #expect(recogniser.deadline == fires)
        #expect(recogniser.advance(to: fires).fired == [Gesture.tap(fingers: 3, count: 1)])
    }

    /// The stream can report a hand's touches again under the numbers they lifted with, beginning
    /// and ending them at once. Read as a landing, that would be a second tap.
    @Test func aHandsLiftReportedAgainIsNoFurtherTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        var concluded = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.060)
        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.061_20)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.061_22)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [3])
        #expect(concluded.fired == [Gesture.tap(fingers: 3, count: 1)])
    }

    /// Drumming fingers come back under the numbers they just lifted with and can stay down for one
    /// report: each is a tap.
    @Test func aTapAReportLongUnderTheNumbersJustLiftedStillCounts() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        var concluded = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.060)
        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.090)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.098)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [3, 3])
        #expect(concluded.fired == [Gesture.tap(fingers: 3, count: 2)])
    }
}
