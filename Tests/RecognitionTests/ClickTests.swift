import Testing

import Recognition

/// A press of the trackpad, made a gesture at the button's release unless the hand slid while it
/// was held. The hand that pressed is a click's and never also a tap.
@Suite struct ClickTests {
    @Test func fingersPressedOnTheGlassAreNotATapWhenTheyLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        stream.lifts(1, 2, 3)
        let lifted = recogniser.read(stream.report(), at: 0.070)

        #expect(lifted.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func aHandPlacedFingerByFingerClicksWithEveryFinger() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        for (index, touch) in [1, 2, 3].enumerated() {
            stream.lands(touch, at: Position(x: 60 + 20 * Double(index), y: 60))
            _ = recogniser.read(stream.report(), at: Instant(0.150 * Double(index)))
        }
        _ = recogniser.read(.pressed(.left), at: 0.600)
        let released = recogniser.read(.released, at: 0.700)

        #expect(released.fired == [Gesture.click(fingers: 3)])
    }

    @Test func aFingerThatStaysDownBetweenClicksClicksAgain() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: Position(x: 60, y: 60))
        stream.lands(2, at: Position(x: 80, y: 60))
        stream.lands(3, at: Position(x: 100, y: 60))
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.100)
        _ = recogniser.read(.released, at: 0.200)
        stream.lifts(2, 3)
        _ = recogniser.read(stream.report(), at: 0.300)
        stream.lands(2, at: Position(x: 81, y: 60))
        stream.lands(3, at: Position(x: 101, y: 60))
        _ = recogniser.read(stream.report(), at: 1)
        _ = recogniser.read(.pressed(.left), at: 1.100)
        let released = recogniser.read(.released, at: 1.200)

        #expect(released.fired == [Gesture.click(fingers: 3)])
    }

    /// The trackpad can give a click's finger back for a few milliseconds as the hand lifts; no
    /// stroke of it may tap for that.
    @Test func aPressingFingerReportedAgainAsTheHandLiftsIsNoTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (index, middle) = (Position(x: 80, y: 70), Position(x: 100, y: 75))
        var concluded: [GestureEvent] = []

        concluded += recogniser.read([down(1, at: index), down(2, at: middle)], at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.050)
        concluded += recogniser.read(.released, at: 0.200)
        concluded += recogniser.read([up(1, at: index), up(2, at: middle)], at: 0.210)
        concluded += recogniser.read([down(2, at: middle)], at: 0.211)
        concluded += recogniser.read([up(2, at: middle)], at: 0.217)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.isEmpty)
        #expect(concluded.fired == [Gesture.click(fingers: 2)])
    }

    @Test func theSameFingersNotPressedAreATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        var concluded = recogniser.read(stream.report(), at: 0.070)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [3])
    }

    @Test func aHandThatSlidWhilePressedSwipesAndIsNoClick() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        var concluded = recogniser.read(stream.report(), at: 0.200)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.260)
        concluded += recogniser.read(.released, at: 0.300)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [.swipe(fingers: 3, .right)])
        #expect(concluded.tapped.isEmpty)
        #expect(concluded.strayed.isEmpty)
    }

    @Test func aPressedHandIsAClickAtTheRelease() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.060)

        #expect(recogniser.read(.released, at: 0.300).fired == [.click(fingers: 3)])
        #expect(recogniser.read(.released, at: 0.400).isEmpty)
    }

    @Test func aHandThatSlidWhilePressedIsNoClickAtTheRelease() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.260)
        _ = recogniser.everythingStillOwed()

        #expect(recogniser.read(.released, at: 0.500).isEmpty)
    }

    /// A finger landing after the press that carries the hand past the drift moves the press too.
    @Test func aCrossingWithTheFingersThatPressedIsNoClickAtTheRelease() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        stream.lands(4)
        _ = recogniser.read(stream.report(), at: 0.070)
        stream.moves(4, to: middleOfTheGlass + Displacement(dx: 20, dy: 0))
        _ = recogniser.read(stream.report(), at: 0.200)
        _ = recogniser.read(stream.report(), at: 0.250)

        #expect(recogniser.read(.released, at: 0.400).fired.isEmpty)
    }

    @Test func aPressAfterASlidPressIsAClickAgain() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        #expect(recogniser.read(.released, at: 0.300).isEmpty)
        _ = recogniser.read(.pressed(.left), at: 0.300)
        _ = recogniser.read(stream.report(), at: 0.350)

        #expect(recogniser.read(.released, at: 0.400).fired == [.click(fingers: 3)])
    }

    /// Measured from where the fingers were at the press, not where they landed.
    @Test func aHandThatMovedBeforeThePressIsAClickIfItHoldsStill() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        _ = recogniser.read(.pressed(.left), at: 0.200)
        _ = recogniser.read(stream.report(), at: 0.250)

        #expect(recogniser.read(.released, at: 0.300).fired == [.click(fingers: 3)])
    }

    @Test(arguments: [1, 2])
    func aPressOfOneOrTwoFingersIsAClickAtItsRelease(_ fingers: Int) {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let touches = Array(1 ... fingers)

        for touch in touches { stream.lands(touch) }
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        var concluded = recogniser.read(.released, at: 0.150)
        for touch in touches { stream.lifts(touch) }
        concluded += recogniser.read(stream.report(), at: 0.150)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [.click(fingers: fingers)])
        #expect(concluded.tapped.isEmpty)
    }

    @Test func aReleaseAfterTheGlassWasForgottenIsNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        #expect(recogniser.read(.stopped, at: 0.050).isEmpty)

        #expect(recogniser.read(.released, at: 0.100).isEmpty)
    }

    @Test func aHandThatLandsAfterThePressIsATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.070)
        stream.lands(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.300)
        stream.lifts(4, 5, 6)
        var concluded = recogniser.read(stream.report(), at: 0.370)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [3])
        #expect(concluded.fired == [Gesture.tap(fingers: 3, count: 1)])
    }

    @Test func aPressDoesNotJoinTheTapBeingCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        var concluded = recogniser.read(stream.report(), at: 0.070)
        stream.lands(4, 5, 6)
        concluded += recogniser.read(stream.report(), at: 0.200)
        _ = recogniser.read(.pressed(.left), at: 0.200)
        stream.lifts(4, 5, 6)
        concluded += recogniser.read(stream.report(), at: 0.260)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [3])
        #expect(concluded.fired == [Gesture.tap(fingers: 3, count: 1)])
    }

    @Test func aClickFiresTheCountedGestureFirst() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.060)
        stream.lands(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.120)
        _ = recogniser.read(.pressed(.left), at: 0.130)
        let released = recogniser.read(.released, at: 0.300)

        #expect(released.first?.fired == Gesture.tap(fingers: 3, count: 1))
        #expect(released.fired == [Gesture.tap(fingers: 3, count: 1), .click(fingers: 3)])
        #expect(released.instants == [0.300, 0.300, 0.300])
        #expect(recogniser.pending == nil)
    }

    @Test func tapsOnEitherSideOfAClickAreCountedApart() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var concluded: [GestureEvent] = []

        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.060)
        stream.lands(4, 5, 6)
        concluded += recogniser.read(stream.report(), at: 0.120)
        concluded += recogniser.read(.pressed(.left), at: 0.130)
        concluded += recogniser.read(.released, at: 0.250)
        stream.lifts(4, 5, 6)
        concluded += recogniser.read(stream.report(), at: 0.260)
        stream.lands(7, 8, 9)
        concluded += recogniser.read(stream.report(), at: 0.360)
        stream.lifts(7, 8, 9)
        concluded += recogniser.read(stream.report(), at: 0.420)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [
            Gesture.tap(fingers: 3, count: 1), .click(fingers: 3), Gesture.tap(fingers: 3, count: 1),
        ])
    }

    /// macOS presses and releases at the finger's lift, heard before that lift's report: the press
    /// finds the finger still down, and its release in the same instant says it was no hand's.
    @Test func aPressReleasedAtOnceIsTapToClicksAndLeavesTheTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1)
        _ = recogniser.read(stream.report(), at: 0)
        var concluded = recogniser.read(.pressed(.left), at: 0.060)
        concluded += recogniser.read(.released, at: 0.060_02)
        stream.lifts(1)
        concluded += recogniser.read(stream.report(), at: 0.060)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [1])
        #expect(concluded.fired == [Gesture.tap(fingers: 1, count: 1)])
        #expect(concluded.clicked.isEmpty)
    }

    /// By the time the button is up the fingers are lifting, so the ring needs them answered
    /// earlier.
    @Test func aClickAnswersTheFingersThatPressedJustBeforeTheClick() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        let released = recogniser.read(.released, at: 0.200)

        #expect(released.clicked.map(\.count) == [3])
        #expect(released.fired == [.click(fingers: 3)])
        #expect(released.first.map { if case .clicked = $0 { true } else { false } } == true)
    }

    @Test func theFingersTheButtonHoldsArePublishedWhileItIsDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        let down = Set(recogniser.strokes.contacts.map(\.id))
        #expect(recogniser.strokes.held.isEmpty)
        _ = recogniser.read(.pressed(.left), at: 0.100)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.100)
        #expect(recogniser.strokes.held == down)
        _ = recogniser.read(.released, at: 0.300)

        #expect(recogniser.strokes.held.isEmpty)
    }

    /// It never left the glass: the stream handed it back at the very spot it ended.
    @Test func aFingerGivenBackWhileItsPressIsUnderWayIsHeldAgain() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let finger = Position(x: 100, y: 80)

        _ = recogniser.read([down(1, at: finger)], at: 0)
        _ = recogniser.read([down(2, at: thumb), up(1, at: finger)], at: 1)
        let pressing = try #require(recogniser.strokes.contacts.last?.id)
        _ = recogniser.read(.pressed(.left), at: 1.2)
        #expect(recogniser.strokes.held == [pressing])
        _ = recogniser.read([down(1, at: finger), up(2, at: thumb)], at: 1.6)
        _ = recogniser.read([down(1, at: finger), down(2, at: thumb)], at: 1.8)

        #expect(recogniser.strokes.contacts.with(pressing)?.landed == 1)
        #expect(recogniser.strokes.held.contains(pressing))
    }

    /// A resting thumb given back on a clear trackpad is read back after a dropout interval as a
    /// visit under an id of its own; the button must hold it under that id. A palm resting since
    /// before is given back with it and keeps the hand on the glass until decided.
    @Test func aThumbReadBackAsANewVisitIsStillHeldByThePress() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))

        stream.lands(9, at: palm)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(1, at: thumb)
        _ = recogniser.read(stream.report(), at: 0.5)
        let firstVisit = try #require(recogniser.strokes.contacts.first { $0.position == thumb }?.id)
        stream.lifts(1, 9)
        _ = recogniser.read(stream.report(), at: 1)
        stream.lands(1, at: thumb)
        stream.lands(9, at: palm)
        _ = recogniser.read(stream.report(), at: 1.03)
        _ = recogniser.read(.pressed(.left), at: 1.04)
        stream.lands(2, at: index)
        stream.lands(3, at: middle)
        _ = recogniser.read(stream.report(), at: 1.06)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 1.2)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 1.25)
        let released = recogniser.read(.released, at: 1.3)

        let pressedWith = try #require(released.clicked.first)
        let readBack = try #require(pressedWith.first { $0.position == thumb })
        #expect(readBack.id != firstVisit)
        #expect(readBack.landed == 1.03)
        #expect(released.fired == [.click(fingers: 1)])
    }

    @Test func aPressThatSlidStillHoldsItsFingers() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.100)
        #expect(recogniser.strokes.held.count == 3)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)

        #expect(recogniser.strokes.held.count == 3)
    }

    @Test func aBrushLandingInThePresssOwnInstantIsNoFingerOfIt() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.100)
        stream.lands(9, at: brush)
        _ = recogniser.read(stream.report(), at: 0.100)

        #expect(recogniser.strokes.held.count == 3)
    }

    @Test func aPressReleasedAtOnceLeavesAnEarlierClickStanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        var concluded = recogniser.read(.released, at: 0.150)
        concluded += recogniser.read(.pressed(.left), at: 0.160)
        concluded += recogniser.read(.released, at: 0.160_02)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.170)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [.click(fingers: 3)])
        #expect(concluded.tapped.isEmpty)
    }

    /// The trackpad ends the finger on the button as others land, its way of hiding a resting
    /// touch; the button is still down, so it is still pressing.
    @Test func fingersLandingBesideAPressingFingerTheTrackpadHidesJoinThePress() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (pressing, a, b, c) = (
            Position(x: 26, y: 56), Position(x: 98, y: 74), Position(x: 118, y: 77), Position(x: 79, y: 59)
        )
        var concluded = recogniser.read([down(2, at: pressing)], at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.200)
        concluded += recogniser.read([up(2, at: pressing), down(4, at: a), down(9, at: b)], at: 0.700)
        concluded += recogniser.read([down(4, at: a), down(8, at: c), down(9, at: b), down(2, at: pressing)], at: 0.717)
        concluded += recogniser.read([down(4, at: a), up(8, at: c), up(9, at: b), up(2, at: pressing)], at: 0.846)
        concluded += recogniser.read([up(4, at: a), down(2, at: pressing)], at: 0.853)
        concluded += recogniser.read([down(2, at: pressing)], at: 1.500)
        // Lifted in between, they land afresh, so where they land is no slide of the press.
        let lower = Displacement(dx: 0, dy: -3)
        concluded += recogniser.read([up(2, at: pressing), down(4, at: a + lower)], at: 2.100)
        concluded += recogniser.read(
            [down(4, at: a + lower), down(9, at: b + lower), down(8, at: c + lower), down(2, at: pressing)],
            at: 2.126)
        concluded += recogniser.read([down(4, at: a + lower), up(8, at: c + lower), up(9, at: b + lower), up(2, at: pressing)], at: 2.182)
        concluded += recogniser.read([up(4, at: a + lower), down(2, at: pressing)], at: 2.197)
        concluded += recogniser.read([down(2, at: pressing)], at: 2.800)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.isEmpty)
        #expect(concluded.fired.isEmpty)
        #expect(recogniser.strokes.contacts.count == 1)
    }

    /// The trackpad leaves the thumb out as they land; carried with them it would copy every swipe.
    @Test func aThumbHoldingTheButtonStaysStillWhileFingersBesideItSwipe() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumbAt = Position(x: 22, y: 25)
        let (a, b, c) = (Position(x: 97, y: 77), Position(x: 119, y: 71), Position(x: 67, y: 67))
        let right = Displacement(dx: 20, dy: 0)

        var concluded = recogniser.read([down(14, at: thumbAt)], at: 0)
        let thumb = try #require(recogniser.strokes.contacts.first?.id)
        concluded += recogniser.read(.pressed(.left), at: 0.150)
        concluded += recogniser.read([up(14, at: thumbAt), down(18, at: a)], at: 1.000)
        concluded += recogniser.read([down(18, at: a), down(21, at: b), down(16, at: c)], at: 1.015)
        concluded += recogniser.read(
            [down(18, at: a + right), down(21, at: b + right), down(16, at: c + right)], at: 1.150)
        let held = try #require(recogniser.strokes.contacts.with(thumb))

        #expect(held.position == thumbAt)
        #expect(concluded.fired.filter { $0.fingers == 1 }.isEmpty)
    }

    @Test func theFingersJoiningAPressHeardWithNothingDownArePressing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(.pressed(.left), at: 0.100)
        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.100)

        #expect(recogniser.strokes.held.count == 3)
    }

    /// Tap to Click for two fingers comes after they lifted, so it finds nothing to press.
    @Test func aPressWithNothingDownLeavesTheTapBeforeIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2)
        var concluded = recogniser.read(stream.report(), at: 0.070)
        concluded += recogniser.read(.pressed(.left), at: 0.370)
        concluded += recogniser.read(.released, at: 0.370_02)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [2])
        #expect(concluded.fired == [Gesture.tap(fingers: 2, count: 1)])
    }

    /// macOS stops reporting one of two fingers as a two-finger click goes down, and reports it
    /// again as the button comes up: neither piece is a tap.
    @Test func aFingerTheStreamDropsWhileTheButtonIsDownIsStillThePresss() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.100)
        stream.lifts(1)
        concluded += recogniser.read(stream.report(), at: 0.100)
        concluded += recogniser.read(.released, at: 0.300)
        stream.lands(1)
        concluded += recogniser.read(stream.report(), at: 0.300)
        stream.lifts(1, 2)
        concluded += recogniser.read(stream.report(), at: 0.310)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [.click(fingers: 2)])
        #expect(concluded.tapped.isEmpty)
    }

    @Test func aFingerTheStreamDropsWhileTheButtonIsDownMovesWithTheHand() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let left = middleOfTheGlass
        let right = middleOfTheGlass + Displacement(dx: 15, dy: 0)
        let step = Displacement(dx: 2, dy: 1)

        stream.lands(1, at: left)
        stream.lands(2, at: right)
        _ = recogniser.read(stream.report(), at: 0)
        let first = recogniser.strokes.contacts.first { $0.position == left }?.id
        _ = recogniser.read(.pressed(.left), at: 0.100)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.110)
        stream.moves(2, to: right + step)
        _ = recogniser.read(stream.report(), at: 0.120)

        let carried = recogniser.strokes.contacts.first { $0.id == first }
        #expect(carried.map { $0.position.distance(to: left + step).value < 0.001 } == true)
    }

    @Test func aTwoFingerPressSlidesAsFarAsTheFingerStillReported() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let right = middleOfTheGlass + Displacement(dx: 15, dy: 0)
        let past = Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 1)

        stream.lands(1)
        stream.lands(2, at: right)
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.100)
        stream.lifts(1)
        concluded += recogniser.read(stream.report(), at: 0.110)
        stream.moves(2, to: right + past)
        concluded += recogniser.read(stream.report(), at: 0.200)
        concluded += recogniser.read(.released, at: 0.300)

        #expect(concluded.fired == [.swipe(fingers: 2, .right)])
    }

    @Test func aFingerLeftOutForSecondsWhileTheButtonIsDownIsStillThePresss() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.100)
        stream.lifts(1)
        concluded += recogniser.read(stream.report(), at: 0.110)
        for second in 1 ... 5 {
            concluded += recogniser.read(stream.report(), at: Instant(Double(second)))
        }
        stream.lands(1)
        concluded += recogniser.read(stream.report(), at: 5.100)
        concluded += recogniser.read(.released, at: 5.200)
        stream.lifts(1, 2)
        concluded += recogniser.read(stream.report(), at: 5.210)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.isEmpty)
        #expect(concluded.fired == [.click(fingers: 2)])
    }

    @Test func aHandTappingWellAfterAPressWithNothingDownIsATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        var concluded = recogniser.read(.pressed(.left), at: 0)
        stream.lands(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.300)
        stream.lifts(1, 2, 3)
        concluded += recogniser.read(stream.report(), at: 0.370)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [3])
    }

    @Test func aFingerOfAPressComingBackOverTheGuardIsStillOfTheHand() {
        var recogniser = Recogniser(thresholds: .guarded)
        var stream = Reporting()

        stream.lands(1)
        stream.lands(2, at: middleOfTheGlass + Displacement(dx: 15, dy: 0))
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.300)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.310)
        stream.lands(1, at: brush)
        _ = recogniser.read(stream.report(), at: 0.500)

        #expect(recogniser.strokes.map(\.fingers) == [2])
    }

    @Test func aFingerOfAPressLiftingInAReportIsWhereThatReportSays() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let right = middleOfTheGlass + Displacement(dx: 15, dy: 0)
        let step = Displacement(dx: 2, dy: 1)

        stream.lands(1)
        stream.lands(2, at: right)
        _ = recogniser.read(stream.report(), at: 0)
        let first = recogniser.strokes.contacts.first { $0.position == middleOfTheGlass }?.id
        _ = recogniser.read(.pressed(.left), at: 0.100)
        stream.moves(2, to: right + step)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.110)

        let lifted = recogniser.strokes.contacts.first { $0.id == first }
        #expect(lifted.map { $0.position.distance(to: middleOfTheGlass).value < 0.001 } == true)
    }

    /// An unvouched click is a false fire.
    @Test func aPressOnATrackpadThatLeftIsNoClick() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        _ = recogniser.read(.disconnected, at: 0.100)
        _ = recogniser.advance(to: 0.300)

        #expect(recogniser.read(.released, at: 0.400).fired.isEmpty)
    }

    @Test func aHandThatClicksAndThenSlidesIsTheClickThenTheSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.050)
        concluded += recogniser.read(.released, at: 0.150)
        stream.moves(1, 2, 3, to: pastTheDrift)
        concluded += recogniser.read(stream.report(), at: 0.300)

        #expect(concluded.fired == [.click(fingers: 3), .swipe(fingers: 3, .right)])
    }

    /// macOS hands the button over ahead of a report stamped before it, so a finger can land by the
    /// stamp yet be heard just after. The click counts it though the event filter could not.
    @Test func aFingerLandingInThePresssOwnFrameIsOneOfItsFingers() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1)
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.pressed(.left), at: 0.100)
        stream.lands(2)
        concluded += recogniser.read(stream.report(), at: 0.099_9)
        concluded += recogniser.read(.released, at: 0.300)
        stream.lifts(1, 2)
        concluded += recogniser.read(stream.report(), at: 0.300)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [.click(fingers: 2)])
        #expect(concluded.tapped.isEmpty)
    }

    /// Heard with only a resting thumb, the press is judged again by the fingers its frame lands:
    /// the thumb was resting, so the press was macOS's.
    @Test func aRestingThumbIsNoFingerOfAPressWhoseFingersLandInItsFrame() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: thumb)
        var concluded = recogniser.read(stream.report(), at: 0)
        concluded += recogniser.read(.pressed(.left), at: 2.000)
        stream.lands(2, at: Position(x: 60, y: 60))
        stream.lands(3, at: Position(x: 80, y: 60))
        stream.lands(4, at: Position(x: 100, y: 60))
        concluded += recogniser.read(stream.report(), at: 1.999_9)
        concluded += recogniser.read(.released, at: 2.200)
        stream.lifts(2, 3, 4)
        concluded += recogniser.read(stream.report(), at: 2.300)

        stream.lands(5, at: Position(x: 61, y: 60))
        stream.lands(6, at: Position(x: 81, y: 60))
        stream.lands(7, at: Position(x: 101, y: 60))
        concluded += recogniser.read(stream.report(), at: 3.000)
        concluded += recogniser.read(.pressed(.left), at: 3.100)
        concluded += recogniser.read(.released, at: 3.300)
        stream.lifts(5, 6, 7)
        concluded += recogniser.read(stream.report(), at: 3.400)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.fired == [.click(fingers: 3)])
        #expect(concluded.tapped.isEmpty)
    }

    /// The stream hands its number to a later landing, so counting it would fire a click with a
    /// finger the hand no longer had.
    @Test func aFingerThatLiftedJustBeforeThePressIsNoFingerOfIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(4)
        _ = recogniser.read(stream.report(), at: 0.500)
        _ = recogniser.read(.pressed(.left), at: 0.520)
        let released = recogniser.read(.released, at: 0.800)

        #expect(released.fired == [.click(fingers: 3)])
        #expect(released.clicked.map(\.count) == [3])
    }

    @Test func aPressRefusesOnlyTheHandThatMadeIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, on: 2)
        _ = recogniser.read(stream.report(on: 2), at: 0)
        stream.lands(2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0.120)
        _ = recogniser.read(.pressed(.left), at: 0.120)
        stream.lifts(2, 3, 4)
        var concluded = recogniser.read(stream.report(), at: 0.180)
        stream.lifts(1, on: 2)
        concluded += recogniser.read(stream.report(on: 2), at: 0.200)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.tapped.map(\.fingers) == [1])
        #expect(concluded.strayed.isEmpty)
    }
}
