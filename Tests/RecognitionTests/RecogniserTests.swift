import Testing

import Recognition

/// The engine's calls, and the time they are made at: never earlier than a read it has already
/// taken.
@Suite struct RecogniserTests {
    /// A machine that sleeps in the timer's window fires it late with an instant already behind
    /// handled reports. Without clamping, a lift is stamped before its own landing and a tap comes
    /// out with a negative duration.
    @Test func timeNeverRunsBackwards() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 1.0)

        #expect(recogniser.read([up(1), up(2)], at: 0.5).tapped.map(\.lifted) == [1.0])
    }

    /// What tells a pad the hand came back after a tap is a finger landing, not a stroke it still
    /// keeps.
    @Test func aLandingOutlastsItsStroke() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read([down(1)], at: 1.0)
        _ = recogniser.read([up(1)], at: 1.05)
        _ = recogniser.everythingStillOwed()

        #expect(recogniser.strokes.isEmpty)
        #expect(recogniser.lastLanding(on: TrackpadNumber(value: 1)) == 1.0)
        #expect(recogniser.lastLanding(on: TrackpadNumber(value: 2)) == nil)
    }

    @Test func aDropoutHealedIsNoLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read([down(1)], at: 1.0)
        _ = recogniser.read([up(1)], at: 1.3)
        _ = recogniser.read([down(1)], at: 1.33)

        #expect(recogniser.lastLanding(on: TrackpadNumber(value: 1)) == 1.0)
    }

    /// The glass forgets the repeated touches as that lift repeated, and the landing they made goes
    /// with them, so a pad still acknowledging the tap does not take it for the hand coming back.
    @Test func aLiftReportedAgainIsNoLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.060)
        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.061_20)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.061_22)
        _ = recogniser.everythingStillOwed()

        #expect(recogniser.lastLanding(on: TrackpadNumber(value: 1)) == 0)
    }

    /// The stream can begin the touches it repeats in reports less than a frame apart; every
    /// landing they made goes, not only the last.
    @Test func aLiftReportedAgainOverTwoReportsIsNoLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.060)
        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0.061_20)
        stream.lands(3)
        _ = recogniser.read(stream.report(), at: 0.061_50)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.061_80)
        _ = recogniser.everythingStillOwed()

        #expect(recogniser.lastLanding(on: TrackpadNumber(value: 1)) == 0)
    }

    @Test func aStopForgetsEveryLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        _ = recogniser.read([down(1)], at: 1.0)
        _ = recogniser.read(.stopped, at: 1.5)

        #expect(recogniser.lastLanding(on: TrackpadNumber(value: 1)) == nil)
    }
}
