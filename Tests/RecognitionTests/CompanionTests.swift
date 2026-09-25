import Testing

import Recognition

/// When a lifted stroke is final, as its companions decide.
@Suite struct CompanionTests {
    /// The wait is asked for only while a companion (a contact that landed with the stroke) is
    /// down.
    @Test func aLiftedContactWaitsADropoutIntervalWhileACompanionIsStillDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        #expect(recogniser.nextRead == nil)

        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.050)
        stream.lifts(2)
        _ = recogniser.read(stream.report(), at: 0.079)
        #expect(recogniser.nextRead == Instant(0.079) + Recogniser.dropoutInterval)

        stream.lifts(3)
        let settled = recogniser.read(stream.report(), at: 0.100)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [0.100])
        #expect(recogniser.nextRead == Instant(0.100) + Thresholds().multiTapInterval)
    }

    /// A stroke that lifted whole is final at its last lift, so a resting palm does not hold a tap
    /// back.
    @Test func aStrokeThatLiftedWholeSettlesAtItsLastLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let palm = Position(x: 130, y: 20)
        let fingers = [down(1, at: Position(x: 60, y: 80)), down(2, at: Position(x: 80, y: 80)), down(3, at: Position(x: 100, y: 80))]

        _ = recogniser.read([down(9, at: palm)], at: 0)
        _ = recogniser.read(fingers + [down(9, at: palm)], at: 1.000)
        let settled = recogniser.read([up(1, at: Position(x: 60, y: 80)), up(2, at: Position(x: 80, y: 80)), up(3, at: Position(x: 100, y: 80)), down(9, at: palm)], at: 1.070)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [1.070])
    }

    /// A stroke that lifted whole has been judged, so a member landing again is a new contact: read
    /// as a dropout, a thumb lifting between taps would make every later tap count one finger
    /// short.
    @Test func aMemberOfAStrokeThatLiftedWholeLandingAgainIsANewContact() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let palm = Position(x: 130, y: 20)
        let (thumb, index, middle) = (Position(x: 40, y: 15), Position(x: 80, y: 80), Position(x: 100, y: 80))
        let land = [down(1, at: thumb), down(2, at: index), down(3, at: middle), down(9, at: palm)]
        let lift = [up(1, at: thumb), up(2, at: index), up(3, at: middle), down(9, at: palm)]
        var settled: [Outcome] = []

        settled += recogniser.read([down(9, at: palm)], at: 0)
        settled += recogniser.read(land, at: 1.000)
        settled += recogniser.read(lift, at: 1.060)
        settled += recogniser.read(land, at: 1.100)
        settled += recogniser.read(lift, at: 1.160)
        settled += recogniser.everythingStillOwed()

        #expect(settled.taps.map(\.fingers) == [3, 3])
        #expect(settled.fired == [Gesture.taps(fingers: 3, count: 2)])
        #expect(settled.refused.map(\.travel).isEmpty)
    }
}
