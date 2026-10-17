import Testing

import Recognition

/// The numbers dropped: when listening stops the glass is forgotten unjudged, and when a gap drops
/// the touch numbers the contacts stay and the press is let go.
@Suite struct ForgettingTheGlassTests {
    /// No report will name the dropped numbers again, so the hand goes unjudged rather than read as
    /// the tap its disappearance would make.
    @Test func stoppingDropsEveryStrokeWithoutJudgingOne() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)

        #expect(recogniser.read(.stopped, at: 0.5).isEmpty)
        #expect(recogniser.strokes.isEmpty)
        #expect(recogniser.deadline == nil)
        #expect(recogniser.advance(to: 1).isEmpty)
    }

    /// Every number went in the gap, so a hand that left in it leaves no report to lift its
    /// contacts. The next report forgets each it shows a finger near, unjudged, and lifts the rest
    /// by omission.
    @Test func aGapInTheStreamTakesItsContactsOffTheGlass() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.100)
        _ = recogniser.read(.gap, at: 0.150)

        #expect(recogniser.strokes.isEmpty)
        #expect(recogniser.fingersDown == 0)
    }

    /// Whether the hand slid can no longer be measured, and an unvouched click is a false fire.
    @Test func aGapInTheStreamLetsGoOfThePress() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        _ = recogniser.read(.gap, at: 0.100)

        #expect(recogniser.read(.released, at: 0.200).fired.isEmpty)
    }

    /// Its contacts stay so a report can lift them, but nothing counts them: the event filter is
    /// told none are down, and the engine must agree or a press is both shown to macOS and clicked.
    @Test func aHandCarriedAcrossAGapIsNotDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.gap, at: 0.100)

        #expect(recogniser.fingersDown == 0)
    }

    /// The next report names the finger again under a new number, so it is down.
    @Test func aFingerReportedAfterAGapIsDown() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1)], at: 0)
        _ = recogniser.read(.gap, at: 0.020)
        _ = recogniser.read([down(1)], at: 0.040)

        #expect(recogniser.fingersDown == 1)
    }

    /// Read as the old contacts lifting, a hand that never moved would tap.
    @Test func aHandStillOnTheGlassAfterAGapIsNoTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: Position(x: 60, y: 60))
        stream.lands(2, at: Position(x: 80, y: 60))
        stream.lands(3, at: Position(x: 100, y: 60))
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.gap, at: 0.050)
        concluded += recogniser.read(stream.report(), at: 0.100)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 2)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.isEmpty)
        #expect(concluded.fired.isEmpty)
    }

    @Test func aPressAfterAGapClicksNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.gap, at: 0.100)
        _ = recogniser.read(.pressed(.left), at: 0.150)

        #expect(recogniser.read(.released, at: 0.400).fired.isEmpty)
    }

    /// A lift under a number the glass never had carries no landing; read as a contact, it would
    /// land and lift at once and be a tap of every resting finger.
    @Test func aLiftOfATouchTheGlassNeverHadIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        let lifted = recogniser.read([up(1), up(2), up(3)], at: 0)
        let resting = recogniser.read([down(1), down(2), down(3)], at: 0.002)
        let later = recogniser.advance(to: 1)

        #expect((lifted + resting + later).tapped.isEmpty)
        #expect(recogniser.strokes.contacts.count == 3)
    }
}
