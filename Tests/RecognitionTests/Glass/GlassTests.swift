import Testing

import Recognition

/// Every stroke the engine has not concluded, each with the instant its tap window closes.
@Suite struct GlassTests {
    @Test func aContactOnItsOwnIsAStrokeWithAWindow() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1)], at: 0)

        #expect(recogniser.strokes.map(\.tapWindowCloses) == [0.250])
    }

    @Test func aStrokesWindowClosesATapWindowAfterItsFirstLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2)
        _ = recogniser.read(stream.report(), at: 0.006)

        #expect(recogniser.strokes.map(\.fingers) == [2])
        #expect(recogniser.strokes.map(\.tapWindowCloses) == [0.250])
    }

    @Test func aCompanionKeepsItsWindowWhenTheContactBesideItLeaves() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        let companion = recogniser.strokes.contacts.map(\.id)[1]
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.05)
        _ = recogniser.read(stream.report(), at: Instant(0.05) + Recogniser.dropoutInterval)

        #expect(recogniser.strokes.contacts.map(\.id) == [companion])
        #expect(recogniser.strokes.map(\.tapWindowCloses) == [0.250])
    }

    /// `strokes` leaving a hidden contact out would report a departure the engine has not
    /// concluded.
    @Test func aHiddenContactIsStillOnTheGlass() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        let resting = recogniser.strokes.contacts.map(\.id)
        _ = recogniser.read([down(2, at: Position(x: 80, y: 80)), up(1, at: thumb)], at: 0.320)

        let hidden = recogniser.strokes.first { $0.contacts.map(\.id) == resting }
        #expect(hidden?.landed == 0)
        #expect(hidden?.tapWindowCloses == 0.250)
    }

    /// Touch 2 stays down: a lone contact is kept only while something is down, else it would
    /// settle at its own lift.
    @Test func aDroppedContactIsOnTheGlassUntilTheDropoutIntervalHasPassed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        let landed = recogniser.strokes.contacts.map(\.id)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.050)
        #expect(recogniser.strokes.contacts.map(\.id) == landed)

        _ = recogniser.read(stream.report(), at: Instant(0.050) + Recogniser.dropoutInterval)
        #expect(recogniser.strokes.contacts.map(\.id) == [landed[1]])
    }

    /// Two resting fingers lift a moment apart and settle together a dropout interval after the
    /// second lift, with no report or deadline between.
    @Test func aDroppedContactLeavesTheGlassAsTimeMovesOn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        let landed = recogniser.strokes.contacts.map(\.id)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 1.000)
        stream.lifts(2)
        _ = recogniser.read(stream.report(), at: 1.050)
        _ = recogniser.advance(to: Instant(1.000) + Recogniser.dropoutInterval + 0.010)

        #expect(recogniser.strokes.contacts.map(\.id) == [landed[1]])
    }
}
