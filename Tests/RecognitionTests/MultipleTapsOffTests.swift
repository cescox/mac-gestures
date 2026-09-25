import Testing

import Recognition

/// With multiple taps off, every tap is a gesture of one tap at its own lift and nothing is left
/// counting; what a tap is and what the palm guard keeps out read as with it on.
@Suite struct MultipleTapsOffTests {
    /// Answered in the very read that lifted it, with no pending gesture or deadline left.
    @Test func withMultipleTapsOffATapIsASingleTapGestureAtItsLift() {
        var recogniser = Recogniser(thresholds: .singles)
        var tapping = Tapping()

        let answered = tapping.tap(3, landing: 0, lifting: 0.070, through: &recogniser)

        #expect(answered.taps.map(\.fingers) == [3])
        #expect(answered.fired == [Gesture.taps(fingers: 3, count: 1)])
        #expect(answered.instants == [0.070, 0.070])
        #expect(recogniser.pending == nil)
        #expect(recogniser.nextRead == nil)
    }

    /// The switch says the person makes no double taps, so two quick taps run the single-tap action
    /// twice.
    @Test func withMultipleTapsOffASecondTapInsideTheIntervalIsAnotherSingle() {
        var recogniser = Recogniser(thresholds: .singles)
        var tapping = Tapping()

        var answered = tapping.tap(3, landing: 0, lifting: 0.070, through: &recogniser)
        answered += tapping.tap(3, landing: 0.200, lifting: 0.270, through: &recogniser)
        answered += recogniser.everythingStillOwed()

        #expect(answered.fired == [Gesture.taps(fingers: 3, count: 1), Gesture.taps(fingers: 3, count: 1)])
        #expect(answered.instants == [0.070, 0.070, 0.270, 0.270])
    }

    @Test func withMultipleTapsOffATapOnTheOtherTrackpadIsItsOwnSingle() {
        var recogniser = Recogniser(thresholds: .singles)
        var tapping = Tapping()

        var answered = tapping.tap(3, landing: 0, lifting: 0.070, on: 1, through: &recogniser)
        answered += tapping.tap(3, landing: 0.200, lifting: 0.270, on: 2, through: &recogniser)

        #expect(answered.fired == [Gesture.taps(fingers: 3, count: 1), Gesture.taps(fingers: 3, count: 1)])
        #expect(answered.taps.map(\.trackpad) == [TrackpadNumber(value: 1), TrackpadNumber(value: 2)])
    }

    /// Turning the switch off moves nothing in flight: a count under way fires on its own deadline.
    @Test func aCountUnderWayWhenMultipleTapsGoOffFiresOnItsDeadline() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var tapping = Tapping()

        _ = tapping.tap(3, landing: 0, lifting: 0.070, through: &recogniser)
        recogniser.set(thresholds: .singles)

        let fires = Instant(0.070) + Thresholds().multiTapInterval
        #expect(recogniser.nextRead == fires)
        let fired = recogniser.read([], at: fires)
        #expect(fired.fired == [Gesture.taps(fingers: 3, count: 1)])
        #expect(fired.instants == [fires])
    }

    /// It displaces the count rather than joining it: the count fires at the tap's lift.
    @Test func aTapWithMultipleTapsOffDisplacesTheCountStillUnderWay() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var tapping = Tapping()

        _ = tapping.tap(3, landing: 0, lifting: 0.070, through: &recogniser)
        recogniser.set(thresholds: .singles)
        let answered = tapping.tap(3, landing: 0.200, lifting: 0.270, through: &recogniser)

        #expect(answered.fired == [Gesture.taps(fingers: 3, count: 1), Gesture.taps(fingers: 3, count: 1)])
        #expect(answered.instants == [0.270, 0.270, 0.270])
        #expect(recogniser.pending == nil)
    }

    /// The switch decides only what happens after a tap is accepted, never what a tap is.
    @Test func withMultipleTapsOffEveryRefusalAndTheGuardReadTheSame() {
        var recogniser = Recogniser(thresholds: Thresholds.guarded.singles)
        var stream = Reporting()

        stream.lands(1, at: Position(x: 40, y: 50))
        stream.lands(2, at: Position(x: 60, y: 50))
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, at: Position(x: 36, y: 50))
        stream.lifts(2, at: Position(x: 64, y: 50))
        let strayed = recogniser.read(stream.report(), at: 0.070)
        #expect(strayed.refused.map(\.travel) == [Millimetres(4)])
        #expect(strayed.fired.isEmpty)

        stream.lands(3, 4)
        _ = recogniser.read(stream.report(), at: 1)
        stream.lifts(3, 4)
        _ = recogniser.read(stream.report(), at: 1.300)
        #expect(recogniser.everythingStillOwed().isEmpty)

        stream.lands(5, 6, 7, 8)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 2)
        stream.lifts(5, 6, 7, 8, 9)
        let brushed = recogniser.read(stream.report(), at: 2.060)
        #expect(brushed.taps.map(\.fingers) == [4])
        #expect(brushed.fired == [Gesture.taps(fingers: 4, count: 1)])
    }
}
