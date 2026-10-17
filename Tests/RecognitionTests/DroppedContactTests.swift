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
        // The finger never moved, so the stream reports it where it was.
        stream.lifts(1, at: Position(x: 79, y: 55))
        _ = recogniser.read(stream.report(), at: 0.030)
        stream.lands(1, at: Position(x: 79, y: 55))
        _ = recogniser.read(stream.report(), at: 0.050)

        #expect(recogniser.strokes.contacts.count == 2)
        #expect(recogniser.strokes.contacts.first?.landed == 0)
        #expect(recogniser.strokes.contacts.first?.origin == middleOfTheGlass)

        stream.lifts(1, 2)
        let settled = recogniser.read(stream.report(), at: 0.070)

        #expect(settled.tapped.map(\.fingers) == [2])
        #expect(settled.tapped.first?.travel == Millimetres(1))
        #expect(settled.tapped.first?.lifted == 0.070)
    }

    /// Touch 2 stays down: a lone contact on a clearing trackpad settles at its own lift, so the
    /// claim would pass for the wrong reason.
    @Test func aTouchLandingAgainPastTheDropoutIntervalIsANewContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2)], at: 0)
        let left = recogniser.strokes.contacts.first?.id
        _ = recogniser.read([down(2)], at: 0.030)

        let past = Instant(0.030 + Recogniser.dropoutInterval + 0.010)
        _ = recogniser.read([down(1, at: Position(x: 49, y: 50)), down(2)], at: past)

        let returned = recogniser.strokes.contacts.first { $0.landed == past }
        #expect(recogniser.strokes.contacts.with(left) == nil)
        #expect(returned?.landed == past)
        #expect(returned?.origin == Position(x: 49, y: 50))
    }

    @Test func aTouchLeftOutAndReportedAgainInsideTheDropoutIntervalIsOneContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 39, y: 50)), down(2)], at: 0)
        let landed = recogniser.strokes.contacts.map(\.id)
        _ = recogniser.read([down(2)], at: 0.030)
        // Left out and still on the glass: dropped, not gone, so the report below reopens it.
        #expect(recogniser.strokes.contacts.map(\.id) == landed)

        _ = recogniser.read([down(1, at: Position(x: 39, y: 50)), down(2)], at: 0.050)

        // Asked by id: its companion has the same landing and would pass regardless.
        let healed = recogniser.strokes.contacts.with(landed[0])
        #expect(recogniser.strokes.contacts.count == 2)
        #expect(healed?.landed == 0)
        #expect(healed?.origin == Position(x: 39, y: 50))
    }

    /// A resting touch the trackpad drops always comes back within the interval, so one that stays
    /// gone was lifted. The thumb of a five-finger tap outlasts the other four, and the next tap
    /// lands just after it leaves: read as a dropout of the old contact it would carry a stale
    /// landing and the second tap would come out one finger short.
    @Test func aTouchThatReturnsWithATapAndLeavesWithItForGoodIsOfThatTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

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
        #expect(settled.tapped.map(\.fingers) == [4])
        #expect(recogniser.deadline == Instant(0.545) + Recogniser.dropoutInterval)

        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [4, 5])
        #expect(settled.tapped.map(\.lifted) == [0.045, 0.545])
        #expect(settled.tapped.last?.contacts.map(\.landed) == [0.515, 0.515, 0.515, 0.515, 0.515])
    }

    /// Published under an id it never had while it rested, so a reader keyed on the id cannot take
    /// the visit for the first one coming back.
    @Test func aTouchReadBackAsAVisitOfItsOwnIsANewContact() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

        stream.lands(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3, 4)
        settled += recogniser.read(stream.report(), at: 0.045)
        stream.lifts(5)
        settled += recogniser.read(stream.report(), at: 0.500)
        let resting = Set(recogniser.strokes.contacts.map(\.id))
        stream.lands(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0.515)
        stream.lifts(1, 2, 3, 4, 5)
        settled += recogniser.read(stream.report(), at: 0.545)
        settled += recogniser.everythingStillOwed()

        let tap = try #require(settled.tapped.last)
        #expect(tap.fingers == 5)
        #expect(resting.count == 1)
        #expect(resting.isDisjoint(with: tap.contacts.map(\.id)))
        #expect(Set(tap.contacts.map(\.id)).count == 5)
    }

    @Test func aRestingTouchReportedAgainAroundATapThatComesBackIsNotOfIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let fingers = [down(1, at: Position(x: 60, y: 80)), down(2, at: Position(x: 80, y: 80)), down(3, at: Position(x: 100, y: 80))]
        let lifts = [up(1, at: Position(x: 60, y: 80)), up(2, at: Position(x: 80, y: 80)), up(3, at: Position(x: 100, y: 80))]
        var settled: [GestureEvent] = []

        settled += recogniser.read([down(9, at: palm)], at: 0)
        settled += recogniser.read([up(9, at: palm)], at: 1.000)
        settled += recogniser.read([down(9, at: palm)], at: 1.060)
        settled += recogniser.read(fingers + [down(9, at: palm)], at: 1.090)
        settled += recogniser.read(lifts + [up(9, at: palm)], at: 1.160)
        #expect(settled.isEmpty)

        settled += recogniser.read([down(9, at: palm)], at: 1.220)

        #expect(settled.tapped.map(\.fingers) == [3])
        #expect(settled.instants == [1.160])
        #expect(recogniser.strokes.contacts.map(\.landed) == [0])
    }

    @Test func aTouchReadBackAsAMemberTakesTheTapsWindow() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

        stream.lands(1, 2)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(2)
        settled += recogniser.read(stream.report(), at: 1.000)
        stream.lands(3)
        settled += recogniser.read(stream.report(), at: 1.030)
        stream.lands(2)
        settled += recogniser.read(stream.report(), at: 1.060)
        stream.lifts(2, 3)
        settled += recogniser.read(stream.report(), at: 1.200)
        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [2])
    }

    /// A finger that stays down hides the returned contact, so the tap cannot wait on it.
    @Test func aTapDoesNotWaitPastTheHoldForAFingerThatStaysDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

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
        #expect(recogniser.deadline == Instant(0.545) + Recogniser.dropoutInterval)

        settled += recogniser.advance(to: 1.000)
        #expect(settled.tapped.map(\.fingers) == [4, 3])

        stream.lifts(1)
        settled += recogniser.read(stream.report(), at: 1.500)
        settled += recogniser.everythingStillOwed()
        #expect(settled.tapped.map(\.fingers) == [4, 3])
    }

    /// The trackpad gives a resting touch back at the very spot it stopped; a finger back anywhere
    /// else really left.
    @Test func aRestingHandLandingAgainInsideTheDropoutIntervalTaps() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

        stream.lands(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 1.000)
        stream.lands(1, 2, 3, at: middleOfTheGlass + nudge)
        settled += recogniser.read(stream.report(), at: 1.030)
        stream.lifts(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 1.090)
        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [3])
        #expect(settled.tapped.first?.landed == 1.030)
        #expect(settled.fired == [Gesture.tap(fingers: 3, count: 1)])
    }

    @Test func aLoneRestingFingerLandingAgainInsideTheDropoutIntervalIsNoTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

        stream.lands(1)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(1)
        settled += recogniser.read(stream.report(), at: 1.000)
        stream.lands(1, at: middleOfTheGlass + nudge)
        settled += recogniser.read(stream.report(), at: 1.030)
        stream.lifts(1)
        settled += recogniser.read(stream.report(), at: 1.090)
        settled += recogniser.everythingStillOwed()

        #expect(settled.isEmpty)
    }

    @Test func aRestingHandGivenBackWhereItEndedIsStillResting() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [GestureEvent] = []

        stream.lands(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 1.000)
        stream.lands(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 1.030)
        #expect(recogniser.strokes.contacts.map(\.landed) == [0, 0, 0])
        stream.lifts(1, 2, 3)
        settled += recogniser.read(stream.report(), at: 1.090)
        settled += recogniser.everythingStillOwed()

        #expect(settled.isEmpty)
    }

    /// The trackpad gives each back to the sensor's last digit, which no finger landing again ever
    /// hits.
    @Test func aRestingTouchGivenBackExactlyWhereItEndedIsTheSameFinger() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (finger, index) = (Position(x: 100, y: 80), Position(x: 80, y: 70))
        var settled: [GestureEvent] = []

        settled += recogniser.read([down(1, at: finger)], at: 0)
        settled += recogniser.read([down(2, at: thumb), up(1, at: finger)], at: 1)
        let resting = try #require(recogniser.strokes.contacts.last?.id)
        settled += recogniser.read([down(1, at: finger), up(2, at: thumb)], at: 1.6)
        settled += recogniser.read([down(1, at: finger), down(2, at: thumb), down(3, at: index)], at: 1.8)
        #expect(recogniser.strokes.contacts.with(resting)?.landed == 1)

        settled += recogniser.read([down(1, at: finger), up(2, at: thumb), up(3, at: index)], at: 1.9)
        settled += recogniser.everythingStillOwed()
        #expect(settled.tapped.map(\.fingers) == [1])
    }
}
