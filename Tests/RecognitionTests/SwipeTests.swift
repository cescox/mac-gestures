import Testing

import Recognition

/// Fingers that go past the drift together while on the glass, fired once at the crossing with the
/// way they went. Exactly at the drift it is still a tap.
@Suite struct SwipeTests {
    /// Lifting afterwards publishes nothing: the stroke has already been answered.
    @Test(arguments: [
        (Displacement(dx: 1, dy: 0), Direction.right), (Displacement(dx: -1, dy: 0), Direction.left),
        (Displacement(dx: 0, dy: 1), Direction.up), (Displacement(dx: 0, dy: -1), Direction.down),
    ])
    func fingersThatGoPastTheDriftOneWayWhileDownAreASwipe(_ way: Displacement, _ direction: Direction) {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let drift = Thresholds().drift.value
        let atTheDrift = middleOfTheGlass + way * drift
        let past = middleOfTheGlass + way * (drift + 0.5)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: atTheDrift)
        #expect(recogniser.read(stream.report(), at: 0.030).isEmpty)
        stream.moves(1, 2, 3, to: past)
        let swiped = recogniser.read(stream.report(), at: 0.060)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, direction)])
        #expect(swiped.instants == [0.060])
        #expect(recogniser.glass.contacts.count == 3)

        stream.lifts(1, 2, 3)
        #expect(recogniser.read(stream.report(), at: 0.090).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func aStrokeThatMovedTogetherExactlyTheDriftIsATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let atTheDrift = middleOfTheGlass + Displacement(dx: Thresholds().drift, dy: 0)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: atTheDrift)
        #expect(recogniser.read(stream.report(), at: 0.030).isEmpty)
        stream.lifts(1, 2, 3)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.refused.isEmpty)
        #expect(settled.fired.isEmpty)
    }

    /// A fast swipe lifts its fingers one at a time; the swipe fires with the count that landed.
    @Test func aFingerThatLiftsBeforeTheCrossingIsStillOfTheSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let partWay = middleOfTheGlass + Displacement(dx: 0, dy: 2)
        let past = middleOfTheGlass + Displacement(dx: 0, dy: 10)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: partWay)
        #expect(recogniser.read(stream.report(), at: 0.045).isEmpty)
        stream.lifts(1)
        #expect(recogniser.read(stream.report(), at: 0.060).isEmpty)
        stream.moves(2, 3, to: past)
        let swiped = recogniser.read(stream.report(), at: 0.075)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .up)])
        stream.lifts(2, 3)
        #expect(recogniser.read(stream.report(), at: 0.090).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// It has settled on its own by then, here as a tap of one: the far side of the dropout
    /// interval.
    @Test func aFingerGoneLongerThanTheDropoutIntervalBeforeTheCrossingIsNotOfTheSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let past = middleOfTheGlass + Displacement(dx: 0, dy: 10)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1)
        #expect(recogniser.read(stream.report(), at: 0.060).isEmpty)
        let settled = recogniser.read([], at: 0.060 + Recogniser.dropoutInterval)
        #expect(settled.taps.map(\.fingers) == [1])

        stream.moves(2, 3, to: past)
        let swiped = recogniser.read(stream.report(), at: 0.200)
        #expect(swiped.fired == [Gesture.swipe(fingers: 2, .up)])
        stream.lifts(2, 3)
        #expect(recogniser.read(stream.report(), at: 0.230).isEmpty)
        // The lone tap's gesture is still counting, as a swipe leaves any counted gesture.
        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 1, count: 1)])
    }

    /// A swipe whose last finger lifts in the report that crosses the drift is still a swipe: a
    /// travel refusal would make the fastest swipes the ones that do nothing.
    @Test func aSwipeThatCrossesAsItsLastFingerLiftsStillFires() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let partWay = middleOfTheGlass + Displacement(dx: -2, dy: 0)
        let past = middleOfTheGlass + Displacement(dx: -10, dy: 0)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: partWay)
        #expect(recogniser.read(stream.report(), at: 0.030).isEmpty)
        stream.lifts(1, 2, 3, at: past)
        let lifted = recogniser.read(stream.report(), at: 0.045)

        #expect(lifted.fired == [Gesture.swipe(fingers: 3, .left)])
        #expect(lifted.refused.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func aDiagonalSwipeReadsAsTheAxisItWentFurtherAlong() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        let mostlyRight = middleOfTheGlass + Displacement(dx: 12, dy: 8)
        stream.moves(1, 2, 3, to: mostlyRight)
        #expect(recogniser.read(stream.report(), at: 0.050).fired
            == [Gesture.swipe(fingers: 3, .right)])

        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.080)
        stream.lands(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 1)
        let mostlyUp = middleOfTheGlass + Displacement(dx: -8, dy: 12)
        stream.moves(4, 5, 6, to: mostlyUp)
        #expect(recogniser.read(stream.report(), at: 1.050).fired
            == [Gesture.swipe(fingers: 3, .up)])
    }

    /// Every member remembers the swipe, so a regrouping cannot lose it.
    @Test func aSwipeFiresOnceAndTheStrokeSaysNothingMore() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 15, dy: 0))
        let swiped = recogniser.read(stream.report(), at: 0.050)
        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .right)])

        let turned = middleOfTheGlass + Displacement(dx: 15, dy: 40)
        stream.moves(1, 2, 3, to: turned)
        #expect(recogniser.read(stream.report(), at: 0.100).isEmpty)
        stream.lifts(1)
        #expect(recogniser.read(stream.report(), at: 0.120).isEmpty)
        stream.moves(2, 3, to: turned + Displacement(dx: 0, dy: 20))
        #expect(recogniser.read(stream.report(), at: 0.150).isEmpty)
        stream.lifts(2, 3)
        #expect(recogniser.read(stream.report(), at: 0.200).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func aSwipeThatHesitatesBeforeMovingStillFires() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        #expect(recogniser.read(stream.report(), at: 0.500).isEmpty)
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 0, dy: -15))
        let swiped = recogniser.read(stream.report(), at: 0.550)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .down)])
        stream.lifts(1, 2, 3)
        #expect(recogniser.read(stream.report(), at: 0.600).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func twoFingersSwipeLikeAnyOtherCount() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, to: middleOfTheGlass + Displacement(dx: 0, dy: 15))
        let swiped = recogniser.read(stream.report(), at: 0.050)

        #expect(swiped.fired == [Gesture.swipe(fingers: 2, .up)])
    }

    /// A swipe neither joins nor displaces the gesture being counted.
    @Test func aSwipeLeavesTheCountedGestureStanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        let tapped = recogniser.read(stream.report(), at: 0.070)
        #expect(tapped.taps.map(\.fingers) == [3])
        let counted = recogniser.pending

        stream.lands(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.150)
        stream.moves(4, 5, 6, to: middleOfTheGlass + Displacement(dx: -15, dy: 0))
        let swiped = recogniser.read(stream.report(), at: 0.200)
        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .left)])
        #expect(recogniser.pending == counted)

        stream.lifts(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.250)
        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    /// A stroke that swiped holds no count back: it was answered while down, so it cannot be the
    /// joining tap however soon it lifted.
    @Test func aStrokeThatSwipedHoldsNoCountBack() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.070)
        let fires = Instant(0.070) + Thresholds().multiTapInterval

        stream.lands(4, at: Position(x: 20, y: 20))
        _ = recogniser.read(stream.report(), at: 0.100)
        stream.lands(5)
        _ = recogniser.read(stream.report(), at: 0.200)
        stream.moves(5, to: middleOfTheGlass + Displacement(dx: -15, dy: 0))
        let swiped = recogniser.read(stream.report(), at: 0.250)
        #expect(swiped.fired == [Gesture.swipe(fingers: 1, .left)])
        stream.lifts(5)
        _ = recogniser.read(stream.report(), at: fires - Recogniser.dropoutInterval / 2)

        #expect(recogniser.nextRead == fires)
        #expect(recogniser.read([], at: fires).fired == [Gesture.taps(fingers: 3, count: 1)])
    }
}
