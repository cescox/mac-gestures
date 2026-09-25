import Testing

import Recognition

/// Every stroke the engine has not concluded, each with the instant its tap window closes.
@Suite struct GlassTests {
    @Test func aContactOnItsOwnIsAStrokeWithAWindow() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1)], at: 0)

        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250])
    }

    @Test func aStrokesWindowClosesATapWindowAfterItsFirstLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2)
        _ = recogniser.read(stream.report(), at: 0.006)

        #expect(recogniser.glass.map(\.fingers) == [2])
        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250])
    }

    @Test func aCompanionKeepsItsWindowWhenTheContactBesideItLeaves() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.05)
        _ = recogniser.read(stream.report(), at: Instant(0.05) + Recogniser.dropoutInterval)

        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 2)])
        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250])
    }

    /// A hidden contact is on the glass: the engine holds it open for its touch to come back, so
    /// leaving it out would report a departure it has not concluded.
    @Test func aHiddenContactIsStillOnTheGlass() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: Position(x: 80, y: 80)), up(1, at: thumb)], at: 0.320)

        let hidden = recogniser.glass.first { $0.contacts.map(\.touch) == [Touch(value: 1)] }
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
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.050)
        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 1), Touch(value: 2)])

        _ = recogniser.read(stream.report(), at: Instant(0.050) + Recogniser.dropoutInterval)
        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 2)])
    }
}
