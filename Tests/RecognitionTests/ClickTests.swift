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
        recogniser.pressed(at: 0)
        stream.lifts(1, 2, 3)
        let lifted = recogniser.read(stream.report(), at: 0.070)

        #expect(lifted.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func theSameFingersNotPressedAreATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        var outcomes = recogniser.read(stream.report(), at: 0.070)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.taps.map(\.fingers) == [3])
    }

    /// One press is one gesture: a click whose fingers then move is not also a swipe.
    @Test func aStrokeThatClickedNeverAlsoSwipes() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        var outcomes = recogniser.read(stream.report(), at: 0.200)
        stream.lifts(1, 2, 3)
        outcomes += recogniser.read(stream.report(), at: 0.260)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.fired.isEmpty)
        #expect(outcomes.taps.isEmpty)
        #expect(outcomes.refused.isEmpty)
    }

    @Test func aPressedHandIsAClickAtTheRelease() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.060)

        #expect(recogniser.released(at: 0.300).fired == [.click(fingers: 3)])
        #expect(recogniser.released(at: 0.400).isEmpty)
    }

    @Test func aHandThatSlidWhilePressedIsNoClickAtTheRelease() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.260)
        _ = recogniser.everythingStillOwed()

        #expect(recogniser.released(at: 0.500).isEmpty)
    }

    @Test func aPressAfterASlidPressIsAClickAgain() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        #expect(recogniser.released(at: 0.300).isEmpty)
        recogniser.pressed(at: 0.300)
        _ = recogniser.read(stream.report(), at: 0.350)

        #expect(recogniser.released(at: 0.400).fired == [.click(fingers: 3)])
    }

    /// Measured from where the fingers were at the press, not where they landed.
    @Test func aHandThatMovedBeforeThePressIsAClickIfItHoldsStill() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.200)
        recogniser.pressed(at: 0.200)
        _ = recogniser.read(stream.report(), at: 0.250)

        #expect(recogniser.released(at: 0.300).fired == [.click(fingers: 3)])
    }

    /// Movement before the press spends none of the press's allowance.
    @Test func movementBeforeThePressIsNotCountedAgainstIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let step = Displacement(dx: 1, dy: 0) * (Thresholds().drift.value * 0.7)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: middleOfTheGlass + step)
        _ = recogniser.read(stream.report(), at: 0.200)
        recogniser.pressed(at: 0.200)
        stream.moves(1, 2, 3, to: middleOfTheGlass + step * 2)
        _ = recogniser.read(stream.report(), at: 0.250)

        #expect(recogniser.released(at: 0.300).fired == [.click(fingers: 3)])
    }

    @Test(arguments: [1, 2])
    func aReleaseAfterAPressWithFewerFingersThanAClickIsNothing(_ fingers: Int) {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        for touch in 1 ... fingers { stream.lands(touch) }
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)

        #expect(recogniser.released(at: 0.100).isEmpty)
    }

    @Test func aReleaseAfterTheGlassWasForgottenIsNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        recogniser.forgetTheGlass()

        #expect(recogniser.released(at: 0.100).isEmpty)
    }

    @Test func aHandThatLandsAfterThePressIsATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.070)
        stream.lands(4, 5, 6)
        _ = recogniser.read(stream.report(), at: 0.300)
        stream.lifts(4, 5, 6)
        var outcomes = recogniser.read(stream.report(), at: 0.370)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.taps.map(\.fingers) == [3])
        #expect(outcomes.fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    @Test func aClickDoesNotJoinTheTapBeingCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        var outcomes = recogniser.read(stream.report(), at: 0.070)
        stream.lands(4, 5, 6)
        outcomes += recogniser.read(stream.report(), at: 0.200)
        recogniser.pressed(at: 0.200)
        stream.lifts(4, 5, 6)
        outcomes += recogniser.read(stream.report(), at: 0.260)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.taps.map(\.fingers) == [3])
        #expect(outcomes.fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    /// With one or two fingers a press is tap-to-click, so it says nothing about the stroke.
    @Test(arguments: [1, 2])
    func aPressWithFewerFingersThanAClickLeavesTheTap(_ fingers: Int) {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let touches = Array(1 ... fingers)

        for touch in touches { stream.lands(touch) }
        _ = recogniser.read(stream.report(), at: 0)
        recogniser.pressed(at: 0)
        for touch in touches { stream.lifts(touch) }
        var outcomes = recogniser.read(stream.report(), at: 0.070)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.taps.map(\.fingers) == [fingers])
    }

    @Test func aPressRefusesOnlyTheHandThatMadeIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, at: Position(x: 20, y: 10))
        _ = recogniser.read(stream.report(), at: 0)
        // Further apart than the together interval, inside the finger's tap window.
        stream.lands(2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0.120)
        recogniser.pressed(at: 0.120)
        stream.lifts(2, 3, 4)
        var outcomes = recogniser.read(stream.report(), at: 0.180)
        stream.lifts(1)
        outcomes += recogniser.read(stream.report(), at: 0.200)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.taps.map(\.fingers) == [1])
        #expect(outcomes.refused.isEmpty)
    }

    // MARK: - The hand a press is made with

    /// The trackpad hides a resting thumb while fingers land and may report it in the same report:
    /// the hand is the fingers that landed last.
    @Test func aThumbReportedAgainBesideTheFingersIsNoPartOfTheHand() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)
        let fingers = [Position(x: 60, y: 60), Position(x: 80, y: 60), Position(x: 100, y: 60)]
        func landing(_ touches: [Int]) -> [Sample] {
            zip(touches, fingers).map { down($0, at: $1) }
        }

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read(landing([2, 3, 4]) + [up(1, at: thumb)], at: 1.000)
        _ = recogniser.read([up(2, at: fingers[0]), up(3, at: fingers[1]), up(4, at: fingers[2])]
            + [down(1, at: thumb)], at: 1.100)
        _ = recogniser.read(landing([5, 6, 7]) + [up(1, at: thumb)], at: 1.600)
        _ = recogniser.read(landing([5, 6, 7]) + [down(1, at: thumb)], at: 1.640)

        #expect(recogniser.hand?.fingers == 3)
    }

    @Test func fingersThatLandedTogetherAreTheHandWhateverTheirCount() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3, 4)
        _ = recogniser.read(stream.report(), at: 0)

        #expect(recogniser.hand?.fingers == 4)
    }

    @Test func nothingOnTheGlassIsNoHand() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        #expect(recogniser.hand == nil)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0.070)

        #expect(recogniser.hand == nil)
    }
}

/// Three fingers landed mid-glass, past the drift together.
private let pastTheDrift = middleOfTheGlass
    + Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 4)
