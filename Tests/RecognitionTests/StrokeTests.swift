import Testing

import Recognition

/// Which contacts are one stroke: close in landing and lifting, on one trackpad, chained link by
/// link. A contact that landed long before is not of them, which leaves a resting palm out.
@Suite struct StrokeTests {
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

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [0.079])

        let fires = Instant(0.079) + Thresholds().multiTapInterval
        #expect(recogniser.nextRead == fires)
        #expect(recogniser.read([], at: fires).fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    @Test func contactsLandingFurtherApartThanTheIntervalAreNotOneTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2)
        _ = recogniser.read(stream.report(), at: 0.1)
        stream.lifts(1, 2)
        let settled = recogniser.read(stream.report(), at: 0.15)

        #expect(settled.taps.map(\.fingers) == [1, 1])
    }

    @Test func contactsLandingInAStaggerAreOneStrokeThoughItsEndsAreFurtherApart() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        #expect(0.140 > Thresholds().togetherInterval)

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2)
        _ = recogniser.read(stream.report(), at: 0.070)
        stream.lands(3)
        _ = recogniser.read(stream.report(), at: 0.140)
        stream.lifts(1, 2, 3)
        let settled = recogniser.read(stream.report(), at: 0.200)

        #expect(settled.taps.map(\.fingers) == [3])
    }

    /// An interval narrower than the dropout interval, so the second lift arrives while the first
    /// finger is still kept.
    @Test func contactsLiftingFurtherApartThanTheIntervalAreNotOneTap() {
        var thresholds = Thresholds()
        thresholds.togetherInterval = Recogniser.dropoutInterval / 2
        var recogniser = Recogniser(thresholds: thresholds)
        var stream = Reporting()
        let apart = 0.060
        #expect(apart > thresholds.togetherInterval && apart < Recogniser.dropoutInterval)

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.05)
        stream.lifts(2)
        let settled = recogniser.read(stream.report(), at: Instant(0.05) + apart)

        #expect(settled.taps.map(\.fingers) == [1, 1])
    }

    /// The whole of the palm rejection: a palm that landed long ago is not of the tap, and does not
    /// hold it back.
    @Test func aContactThatLandedLongAgoIsLeftOutOfTheTapBesideIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: Position(x: 20, y: 20))
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2, 3)
        _ = recogniser.read(stream.report(), at: 1.0)
        stream.lifts(2, 3)
        let settled = recogniser.read(stream.report(), at: 1.07)

        #expect(settled.taps.map(\.fingers) == [2])
    }

    @Test func contactsOnTwoTrackpadsNeverJoinTheSameTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, on: 1)
        stream.lands(3, 4, on: 2)
        _ = recogniser.read(stream.report(on: 1), at: 0)
        _ = recogniser.read(stream.report(on: 2), at: 0)
        stream.lifts(1, 2, on: 1)
        stream.lifts(3, 4, on: 2)
        let settled = recogniser.read(stream.report(on: 1), at: 0.07)
            + recogniser.read(stream.report(on: 2), at: 0.07)

        #expect(settled.taps.map(\.fingers) == [2, 2])
    }

    @Test func aThresholdChangeReachesAStrokeAlreadyInFlight() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2)
        _ = recogniser.read(stream.report(), at: 0.100)

        var loosened = Thresholds()
        loosened.togetherInterval = 0.150
        recogniser.set(thresholds: loosened)
        stream.lifts(1, 2)
        #expect(recogniser.read(stream.report(), at: 0.150).taps.map(\.fingers) == [2])
    }
}
