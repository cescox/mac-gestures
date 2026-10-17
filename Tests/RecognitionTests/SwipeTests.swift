import Testing

import Recognition

/// Fingers that go past the drift together while on the glass, fired once at the crossing with the
/// way they went, ending the gesture being counted. Exactly at the drift it is still a tap.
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
        #expect(recogniser.read(stream.report(), at: 0.030).withoutMoves.isEmpty)
        stream.moves(1, 2, 3, to: past)
        let swiped = recogniser.read(stream.report(), at: 0.060)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, direction)])
        #expect(swiped.withoutMoves.instants == [0.060])
        #expect(recogniser.strokes.contacts.count == 3)

        stream.lifts(1, 2, 3)
        #expect(recogniser.read(stream.report(), at: 0.090).withoutMoves.isEmpty)
        #expect(recogniser.everythingStillOwed().withoutMoves.isEmpty)
    }

    @Test func aStrokeThatMovedTogetherExactlyTheDriftIsATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let atTheDrift = middleOfTheGlass + Displacement(dx: Thresholds().drift, dy: 0)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: atTheDrift)
        #expect(recogniser.read(stream.report(), at: 0.030).withoutMoves.isEmpty)
        stream.lifts(1, 2, 3)
        let settled = recogniser.read(stream.report(), at: 0.060)

        #expect(settled.tapped.map(\.fingers) == [3])
        #expect(settled.strayed.isEmpty)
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
        #expect(recogniser.read(stream.report(), at: 0.045).withoutMoves.isEmpty)
        stream.lifts(1)
        #expect(recogniser.read(stream.report(), at: 0.060).withoutMoves.isEmpty)
        stream.moves(2, 3, to: past)
        let swiped = recogniser.read(stream.report(), at: 0.075)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .up)])
        stream.lifts(2, 3)
        #expect(recogniser.read(stream.report(), at: 0.090).withoutMoves.isEmpty)
        #expect(recogniser.everythingStillOwed().withoutMoves.isEmpty)
    }

    /// Kept in case the trackpad only dropped it, but nothing says it is still there: the fingers
    /// still down swipe as the three they are.
    @Test func aFingerRaisedFromARestingHandIsNotOfTheSwipeTheRestMake() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let past = middleOfTheGlass + Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 0.5)

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0.010)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 1.000)
        _ = recogniser.read(stream.report(), at: 1.500)
        #expect(recogniser.fingersDown == 3)

        stream.moves(2, 3, 4, to: past)
        let swiped = recogniser.read(stream.report(), at: 1.515)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .right)])
        #expect(swiped.begun.map(\.fingers) == [3])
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
        #expect(recogniser.read(stream.report(), at: 0.060).withoutMoves.isEmpty)
        let settled = recogniser.advance(to: 0.060 + Recogniser.dropoutInterval)
        #expect(settled.tapped.map(\.fingers) == [1])

        stream.moves(2, 3, to: past)
        let swiped = recogniser.read(stream.report(), at: 0.200)
        // The lone tap's count goes first, ended by the swipe.
        #expect(swiped.fired == [Gesture.tap(fingers: 1, count: 1), Gesture.swipe(fingers: 2, .up)])
        stream.lifts(2, 3)
        #expect(recogniser.read(stream.report(), at: 0.230).withoutMoves.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// A stray here would make the fastest swipes the ones that do nothing.
    @Test func aSwipeThatCrossesAsItsLastFingerLiftsStillFires() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let partWay = middleOfTheGlass + Displacement(dx: -2, dy: 0)
        let past = middleOfTheGlass + Displacement(dx: -10, dy: 0)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: partWay)
        #expect(recogniser.read(stream.report(), at: 0.030).withoutMoves.isEmpty)
        stream.lifts(1, 2, 3, at: past)
        let lifted = recogniser.read(stream.report(), at: 0.045)

        #expect(lifted.fired == [Gesture.swipe(fingers: 3, .left)])
        #expect(lifted.strayed.isEmpty)
        #expect(recogniser.everythingStillOwed().withoutMoves.isEmpty)
    }

    /// Read as fingers, the repeated touches would cross and fire the swipe a second time.
    @Test func aSwipesLiftReportedAgainSwipesNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let behind = middleOfTheGlass + Displacement(dx: 4, dy: 0)

        stream.lands(1, 2, 3, 4)
        var concluded = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, 4, to: pastTheDrift)
        concluded += recogniser.read(stream.report(), at: 0.050)
        stream.lifts(1, 2, 3, 4)
        concluded += recogniser.read(stream.report(), at: 0.100)
        stream.lands(1, 2, 3, 4, at: behind)
        concluded += recogniser.read(stream.report(), at: 0.101_20)
        stream.lifts(1, 2, 3, 4, at: pastTheDrift)
        concluded += recogniser.read(stream.report(), at: 0.101_22)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.withoutMoves.fired == [Gesture.swipe(fingers: 4, .right)])
        #expect(concluded.tapped.isEmpty)
        #expect(concluded.strayed.isEmpty)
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
        #expect(recogniser.read(stream.report(), at: 0.100).withoutMoves.isEmpty)
        stream.lifts(1)
        #expect(recogniser.read(stream.report(), at: 0.120).withoutMoves.isEmpty)
        stream.moves(2, 3, to: turned + Displacement(dx: 0, dy: 20))
        #expect(recogniser.read(stream.report(), at: 0.150).withoutMoves.isEmpty)
        stream.lifts(2, 3)
        #expect(recogniser.read(stream.report(), at: 0.200).withoutMoves.isEmpty)
        #expect(recogniser.everythingStillOwed().withoutMoves.isEmpty)
    }

    @Test func aStrokeSaysWhenItCrossed() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        #expect(recogniser.strokes.map(\.crossed) == [nil])
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.050)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.200)

        #expect(recogniser.strokes.map(\.crossed).allSatisfy { $0 == 0.050 })
    }

    @Test func aSwipeThatHesitatesBeforeMovingStillFires() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        #expect(recogniser.read(stream.report(), at: 0.500).withoutMoves.isEmpty)
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 0, dy: -15))
        let swiped = recogniser.read(stream.report(), at: 0.550)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .down)])
        stream.lifts(1, 2, 3)
        #expect(recogniser.read(stream.report(), at: 0.600).withoutMoves.isEmpty)
        #expect(recogniser.everythingStillOwed().withoutMoves.isEmpty)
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

    @Test func aSwipeFiresTheCountedGestureFirst() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.060)

        stream.lands(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.120)
        stream.moves(4, 5, 6, to: middleOfTheGlass + Displacement(dx: -15, dy: 0))
        let swiped = recogniser.read(stream.report(), at: 0.150)

        #expect(swiped.first?.fired == Gesture.tap(fingers: 3, count: 1))
        #expect(swiped.fired == [Gesture.tap(fingers: 3, count: 1), Gesture.swipe(fingers: 3, .left)])
        #expect(swiped.withoutMoves.instants == [0.150, 0.150])
        #expect(recogniser.pending == nil)

        stream.lifts(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.180)
        #expect(recogniser.everythingStillOwed().fired.isEmpty)
    }

    /// One finger sliding is pointing: a resting thumb or a finger creeping between taps.
    @Test func aLoneFingerSwipingLeavesTheCountStanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var concluded: [GestureEvent] = []

        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.060)
        stream.lands(4, at: thumb)
        concluded += recogniser.read(stream.report(), at: 0.120)
        stream.moves(4, to: thumb + Displacement(dx: 10, dy: 0))
        let swiped = recogniser.read(stream.report(), at: 0.150)
        stream.lifts(4)
        concluded += swiped + recogniser.read(stream.report(), at: 0.180)
        stream.lands(5, 6, 7)
        concluded += recogniser.read(stream.report(), at: 0.240)
        stream.lifts(5, 6, 7)
        concluded += recogniser.read(stream.report(), at: 0.300)
        concluded += recogniser.everythingStillOwed()

        #expect(swiped.fired == [Gesture.swipe(fingers: 1, .right)])
        #expect(concluded.fired == [Gesture.swipe(fingers: 1, .right), Gesture.tap(fingers: 3, count: 2)])
    }

    @Test func aSwipeOfFewerFingersThanTheCountLeavesItStanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var concluded: [GestureEvent] = []

        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.060)
        stream.lands(4, 5)
        concluded += recogniser.read(stream.report(), at: 0.120)
        stream.moves(4, 5, to: pastTheDrift)
        concluded += recogniser.read(stream.report(), at: 0.150)
        stream.lifts(4, 5)
        concluded += recogniser.read(stream.report(), at: 0.180)
        stream.lands(6, 7, 8)
        concluded += recogniser.read(stream.report(), at: 0.240)
        stream.lifts(6, 7, 8)
        concluded += recogniser.read(stream.report(), at: 0.300)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [Gesture.swipe(fingers: 2, .right), Gesture.tap(fingers: 3, count: 2)])
    }

    @Test func tapsOnEitherSideOfASwipeAreCountedApart() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var concluded: [GestureEvent] = []

        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.060)
        stream.lands(4, 5, 6)
        concluded += recogniser.read(stream.report(), at: 0.120)
        stream.moves(4, 5, 6, to: middleOfTheGlass + Displacement(dx: -15, dy: 0))
        concluded += recogniser.read(stream.report(), at: 0.150)
        stream.lifts(4, 5, 6)
        concluded += recogniser.read(stream.report(), at: 0.180)
        stream.lands(7, 8, 9)
        concluded += recogniser.read(stream.report(), at: 0.240)
        stream.lifts(7, 8, 9)
        concluded += recogniser.read(stream.report(), at: 0.300)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [
            Gesture.tap(fingers: 3, count: 1), Gesture.swipe(fingers: 3, .left),
            Gesture.tap(fingers: 3, count: 1),
        ])
    }
}
