import Testing

import Recognition

/// A touch reported gone and back inside the dropout interval is one contact keeping its real
/// landing and origin; past the interval it is a new one.
@Suite struct DroppedContactTests {
    @Test func aTouchReportedGoneAndBackInsideTheDropoutIntervalIsOneContact() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, to: Position(x: 79, y: 55))
        _ = recogniser.read(stream.report(), at: 0.020)
        // Gone and back at the coordinate it last had: a re-issued touch is reported where it was.
        stream.lifts(1, at: Position(x: 79, y: 55))
        _ = recogniser.read(stream.report(), at: 0.030)
        stream.lands(1, at: Position(x: 79, y: 55))
        _ = recogniser.read(stream.report(), at: 0.050)

        #expect(recogniser.glass.contacts.count == 2)
        #expect(recogniser.glass.contacts.first?.landed == 0)
        #expect(recogniser.glass.contacts.first?.origin == middleOfTheGlass)

        stream.lifts(1, 2)
        let settled = recogniser.read(stream.report(), at: 0.070)

        #expect(settled.taps.map(\.fingers) == [2])
        #expect(settled.taps.first?.travel == Millimetres(1))
        #expect(settled.taps.first?.lifted == 0.070)
    }

    /// Touch 2 stays down: a lone contact on a clearing trackpad settles at its own lift, so the
    /// claim would pass for the wrong reason.
    @Test func aTouchLandingAgainPastTheDropoutIntervalIsANewContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2)], at: 0)
        _ = recogniser.read([down(2)], at: 0.030)

        let past = Instant(0.030 + Recogniser.dropoutInterval + 0.010)
        _ = recogniser.read([down(1, at: Position(x: 49, y: 50)), down(2)], at: past)

        let returned = recogniser.glass.contacts.first { $0.touch == Touch(value: 1) }
        #expect(returned?.landed == past)
        #expect(returned?.origin == Position(x: 49, y: 50))
    }

    @Test func aTouchLeftOutAndReportedAgainInsideTheDropoutIntervalIsOneContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 45, y: 50)), down(2)], at: 0)
        _ = recogniser.read([down(2)], at: 0.030)
        // Left out and still on the glass: dropped, not gone, so the report below reopens it.
        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 1), Touch(value: 2)])

        _ = recogniser.read([down(1, at: Position(x: 45, y: 50)), down(2)], at: 0.050)

        // Asked of touch 1 by name: its companion has the same landing and origin, so any would
        // pass.
        let healed = recogniser.glass.contacts.first { $0.touch == Touch(value: 1) }
        #expect(recogniser.glass.contacts.count == 2)
        #expect(healed?.landed == 0)
        #expect(healed?.origin == Position(x: 45, y: 50))
    }

    /// A resting touch the trackpad drops always comes back within the interval, so one that stays
    /// gone was lifted. The thumb of a five-finger tap outlasts the other four, and the next tap
    /// lands just after it leaves: read as a dropout of the old contact it would carry a stale
    /// landing and the second tap would come out one finger short.
    @Test func aTouchThatReturnsWithATapAndLeavesWithItForGoodIsOfThatTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [Outcome] = []

        stream.lands(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3, 4)
        settled += recogniser.read(stream.report(), at: 0.045)
        stream.lifts(5)
        settled += recogniser.read(stream.report(), at: 0.500)
        stream.lands(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0.515)
        stream.lifts(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0.545)
        #expect(settled.taps.map(\.fingers) == [4])
        #expect(recogniser.nextRead == Instant(0.545) + Recogniser.dropoutInterval)

        settled += recogniser.everythingStillOwed()

        #expect(settled.taps.map(\.fingers) == [4, 5])
        #expect(settled.taps.map(\.lifted) == [0.045, 0.545])
        #expect(settled.taps.last?.contacts.map(\.landed) == [0.515, 0.515, 0.515, 0.515, 0.515])
    }

    /// The other half: a resting touch re-issued around a tap comes back, so it is not of the tap.
    @Test func aRestingTouchReIssuedAroundATapThatComesBackIsNotOfIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let palm = Position(x: 130, y: 20)
        let fingers = [down(1, at: Position(x: 60, y: 80)), down(2, at: Position(x: 80, y: 80)), down(3, at: Position(x: 100, y: 80))]
        let lifts = [up(1, at: Position(x: 60, y: 80)), up(2, at: Position(x: 80, y: 80)), up(3, at: Position(x: 100, y: 80))]
        var settled: [Outcome] = []

        settled += recogniser.read([down(9, at: palm)], at: 0)
        settled += recogniser.read([up(9, at: palm)], at: 1.000)
        settled += recogniser.read([down(9, at: palm)], at: 1.060)
        settled += recogniser.read(fingers + [down(9, at: palm)], at: 1.090)
        settled += recogniser.read(lifts + [up(9, at: palm)], at: 1.160)
        #expect(settled.isEmpty)

        settled += recogniser.read([down(9, at: palm)], at: 1.220)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [1.160])
        #expect(recogniser.glass.contacts.map(\.landed) == [0])
    }

    /// A finger that stays down hides the returned contact, so the tap cannot wait on it.
    @Test func aTapDoesNotWaitPastTheHoldForAFingerThatStaysDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [Outcome] = []

        stream.lands(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3, 4)
        settled += recogniser.read(stream.report(), at: 0.045)
        stream.lifts(5)
        settled += recogniser.read(stream.report(), at: 0.500)
        stream.lands(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0.515)
        stream.lifts(2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0.545)
        #expect(recogniser.nextRead == Instant(0.545) + Recogniser.dropoutInterval)

        settled += recogniser.read([], at: 1.000)
        #expect(settled.taps.map(\.fingers) == [4, 3])

        stream.lifts(1)
        settled += recogniser.read(stream.report(), at: 1.500)
        settled += recogniser.everythingStillOwed()
        #expect(settled.taps.map(\.fingers) == [4, 3])
    }
}
