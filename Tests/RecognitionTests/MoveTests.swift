import Testing

import Recognition

/// Fingers that land together and go past the drift together begin one gesture: `began` at the
/// crossing, `moved` on each report, `ended` once at the first lift or wherever the engine loses
/// the hand.
@Suite struct MoveTests {
    // MARK: - Beginning

    @Test func aCrossingBeginsAMoveJustBeforeItsSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let drift = Thresholds().drift.value

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 1, dy: 0) * drift)
        #expect(recogniser.read(stream.report(), at: 0.030).isEmpty)
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 1, dy: 0) * (drift + 0.5))
        let crossed = recogniser.read(stream.report(), at: 0.060)

        #expect(crossed.first.map { if case .began = $0 { true } else { false } } == true)
        #expect(crossed.begun.map(\.fingers) == [3])
        #expect(crossed.begun.map(\.since) == [0])
        #expect(crossed.fired == [Gesture.swipe(fingers: 3, .right)])
        #expect(crossed.instants == [0.060, 0.060])
    }

    /// The same measure that decides whether the press slid, so one press is a click or a move,
    /// never both.
    @Test func aPressedHandIsMeasuredFromThePressSoItIsAClickOrAMoveNeverBoth() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let step = Displacement(dx: 1, dy: 0) * (Thresholds().drift.value * 0.7)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: middleOfTheGlass + step)
        _ = recogniser.read(stream.report(), at: 0.200)
        _ = recogniser.read(.pressed(.left), at: 0.200)
        stream.moves(1, 2, 3, to: middleOfTheGlass + step * 2)
        let moved = recogniser.read(stream.report(), at: 0.250)

        #expect(moved.begun.isEmpty)
        #expect(recogniser.read(.released, at: 0.300).fired == [.click(fingers: 3)])
    }

    @Test func aPressedHandPastTheDriftSinceThePressBeginsFromThePressAndIsNoClick() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let drift = Thresholds().drift.value
        let before = Displacement(dx: 1, dy: 0) * (drift * 0.7)
        let after = Displacement(dx: 1, dy: 0) * (drift + 1)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: middleOfTheGlass + before)
        _ = recogniser.read(stream.report(), at: 0.200)
        _ = recogniser.read(.pressed(.left), at: 0.200)
        stream.moves(1, 2, 3, to: middleOfTheGlass + before + after)
        let moved = recogniser.read(stream.report(), at: 0.250)

        #expect(moved.begun.map(\.fingers) == [3])
        #expect(moved.begun.map(\.displacement) == [after])
        #expect(moved.begun.map(\.since) == [0.200])
        #expect(moved.fired == [.swipe(fingers: 3, .right)])
        #expect(recogniser.read(.released, at: 0.300).fired.isEmpty)
    }

    @Test func aHandThatClickedIsMeasuredFromTheRelease() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let drift = Thresholds().drift.value
        let pressed = Displacement(dx: 1, dy: 0) * (drift * 0.7)
        let released = Displacement(dx: 1, dy: 0) * (drift * 0.7)
        let further = Displacement(dx: 1, dy: 0) * (drift + 1)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        stream.moves(1, 2, 3, to: middleOfTheGlass + pressed)
        _ = recogniser.read(stream.report(), at: 0.100)
        #expect(recogniser.read(.released, at: 0.200).fired == [.click(fingers: 3)])
        stream.moves(1, 2, 3, to: middleOfTheGlass + pressed + released)
        let little = recogniser.read(stream.report(), at: 0.300)
        stream.moves(1, 2, 3, to: middleOfTheGlass + pressed + further)
        let far = recogniser.read(stream.report(), at: 0.400)

        #expect(little.begun.isEmpty)
        #expect(far.begun.map(\.fingers) == [3])
        #expect(far.begun.map(\.since) == [0.200])
        #expect(far.fired == [.swipe(fingers: 3, .right)])
    }

    /// Measured from the release instead, the return alone would carry the hand past the drift.
    @Test func aFingerThatClickedAndComesBackElsewhereBeginsNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.010)
        _ = recogniser.read(.released, at: 0.020)
        _ = recogniser.read(stream.report(), at: 0.300)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.500)
        stream.lands(1, at: middleOfTheGlass + Displacement(dx: 12, dy: 0))
        let back = recogniser.read(stream.report(), at: 0.550)

        #expect(back.begun.isEmpty)
        #expect(back.fired.isEmpty)
    }

    /// Measured from where it came back, the press would click.
    @Test func aPressedFingerComingBackWhileHeldIsStillMeasuredFromThePress() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let slid = middleOfTheGlass + Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 1)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.010)
        _ = recogniser.read(stream.report(), at: 0.300)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.500)
        stream.lands(1, at: slid)
        stream.moves(2, 3, to: slid)
        _ = recogniser.read(stream.report(), at: 0.550)

        #expect(recogniser.read(.released, at: 0.600).fired.isEmpty)
    }

    @Test func aHandThatLostAFingerAfterItsPressMovesWithTheFingersLeft() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let far = middleOfTheGlass + Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 2)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.010)
        stream.lifts(3)
        _ = recogniser.read(stream.report(), at: 0.050)
        _ = recogniser.read(.released, at: 0.100)
        _ = recogniser.read(stream.report(), at: 0.200)
        stream.moves(1, 2, to: far)
        let crossed = recogniser.read(stream.report(), at: 0.300)
        stream.lifts(1, 2)
        let lifted = recogniser.read(stream.report(), at: 0.500) + recogniser.everythingStillOwed()

        #expect(crossed.begun.map(\.fingers) == [2])
        #expect(lifted.ended.map(\.fingers) == [2])
        #expect((crossed + lifted).endings == [0.500])
    }

    @Test func aHandPlacedSlowlyBeginsOneMoveOfEveryFinger() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let fingers = [Position(x: 60, y: 60), Position(x: 80, y: 60), Position(x: 100, y: 60)]
        let past = Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 1)

        stream.lands(1, at: fingers[0])
        var events = recogniser.read(stream.report(), at: 0)
        stream.lands(2, at: fingers[1])
        events += recogniser.read(stream.report(), at: 0.150)
        stream.lands(3, at: fingers[2])
        events += recogniser.read(stream.report(), at: 0.300)
        stream.moves(1, to: fingers[0] + past)
        stream.moves(2, to: fingers[1] + past)
        stream.moves(3, to: fingers[2] + past)
        events += recogniser.read(stream.report(), at: 0.500)

        #expect(events.begun.map(\.fingers) == [3])
    }

    @Test func aFingerJoiningAMovingHandBeginsNoMoveOfItsOwn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let beside = middleOfTheGlass + Displacement(dx: 0, dy: 15)
        let past = Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 1)

        stream.lands(1, 2, 3)
        var events = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        events += recogniser.read(stream.report(), at: 0.100)
        stream.lands(4, at: beside)
        events += recogniser.read(stream.report(), at: 0.150)
        stream.moves(1, 2, 3, to: pastTheDrift + past)
        stream.moves(4, to: beside + past)
        events += recogniser.read(stream.report(), at: 0.250)

        #expect(events.begun.map(\.fingers) == [3])
    }

    @Test func aThumbRestingAfterAClickJoinsNoLaterMove() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let far = middleOfTheGlass + Displacement(dx: 1, dy: 0) * (Thresholds().drift.value * 3)

        stream.lands(9, at: thumb)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.050)
        _ = recogniser.read(stream.report(), at: 0.100)
        _ = recogniser.read(.released, at: 0.150)
        _ = recogniser.read(stream.report(), at: 0.600)
        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 1.000)
        stream.moves(1, 2, to: far)
        let first = recogniser.read(stream.report(), at: 1.100)
        stream.lifts(1, 2)
        _ = recogniser.read(stream.report(), at: 1.300)
        _ = recogniser.read(stream.report(), at: 1.800)
        stream.lands(3, 4)
        _ = recogniser.read(stream.report(), at: 2.000)
        stream.moves(3, 4, to: far)
        let second = recogniser.read(stream.report(), at: 2.100)

        #expect(first.begun.map(\.fingers) == [2])
        #expect(second.begun.map(\.fingers) == [2])
    }

    @Test func aFingerLandingWithAPressedHandMovesWithIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let far = middleOfTheGlass + Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 2)

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        _ = recogniser.read(.pressed(.left), at: 0.010)
        stream.lands(4)
        _ = recogniser.read(stream.report(), at: 0.040)
        stream.moves(1, 2, 3, 4, to: far)
        let crossed = recogniser.read(stream.report(), at: 0.200)

        #expect(crossed.begun.map(\.fingers) == [4])
    }

    @Test func aHandLiftingAsItCrossesBeginsNoMove() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, at: pastTheDrift)
        stream.moves(2, 3, to: pastTheDrift)
        let crossed = recogniser.read(stream.report(), at: 0.100) + recogniser.everythingStillOwed()

        #expect(crossed.begun.isEmpty)
        #expect(crossed.ended.isEmpty)
        #expect(crossed.fired == [Gesture.swipe(fingers: 3, .right)])
    }

    /// At the crossing a dropout looks like a lift; a move begun from it would be a click nobody
    /// made.
    @Test func aFingerDroppedOutAsTheHandCrossesBeginsNoMove() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let further = pastTheDrift + Displacement(dx: 5, dy: 0)

        stream.lands(1, 2, 3)
        var events = recogniser.read(stream.report(), at: 0)
        stream.lifts(1, at: pastTheDrift)
        stream.moves(2, 3, to: pastTheDrift)
        events += recogniser.read(stream.report(), at: 0.100)
        stream.lands(1, at: further)
        stream.moves(2, 3, to: further)
        events += recogniser.read(stream.report(), at: 0.120)
        stream.lifts(1, 2, 3)
        events += recogniser.read(stream.report(), at: 0.400) + recogniser.everythingStillOwed()

        #expect(events.begun.isEmpty)
        #expect(events.fired == [Gesture.swipe(fingers: 3, .right)])
    }

    // MARK: - Moving

    @Test func howFarTheHandHasGoneIsReadOnEveryReport() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()

        stream.lands(1, 2, 3)
        moves.absorb(recogniser.read(stream.report(), at: 0))
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 5, dy: 0))
        moves.absorb(recogniser.read(stream.report(), at: 0.030))
        #expect(moves.displacements == [Displacement(dx: 5, dy: 0)])
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 5, dy: 8))
        moves.absorb(recogniser.read(stream.report(), at: 0.060))
        #expect(moves.displacements == [Displacement(dx: 5, dy: 8)])
    }

    @Test func oneFingerJumpingMovesTheHandByNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()
        let step = Displacement(dx: 1, dy: 0)

        stream.lands(1, 2, 3)
        moves.absorb(recogniser.read(stream.report(), at: 0))
        stream.moves(1, 2, 3, to: pastTheDrift)
        moves.absorb(recogniser.read(stream.report(), at: 0.100))
        stream.moves(1, 2, to: pastTheDrift + step)
        stream.moves(3, to: pastTheDrift + step * 8)
        moves.absorb(recogniser.read(stream.report(), at: 0.115))

        #expect(moves.displacements == [Displacement(dx: 11, dy: 0)])
    }

    @Test func aReportTheHandDidNotMoveInMovesNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        #expect(recogniser.read(stream.report(), at: 0.100).begun.count == 1)
        stream.lands(4, on: 2)
        let elsewhere = recogniser.read(stream.report(on: 2), at: 0.110)
        let empty = recogniser.read([], at: 0.120)
        let still = recogniser.read(stream.report(), at: 0.130)

        #expect((elsewhere + empty + still).steps.isEmpty)
    }

    /// Counted from where it came back, never where it was lost, which would add the whole gap at
    /// once.
    @Test func aFingerReopenedAfterADropoutDoesNotJumpTheMove() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()
        let step = Displacement(dx: 3, dy: 0)
        var at = middleOfTheGlass

        stream.lands(1, 2, 3, at: at)
        moves.absorb(recogniser.read(stream.report(), at: 0))
        at = at + step * 2
        stream.moves(1, 2, 3, to: at)
        moves.absorb(recogniser.read(stream.report(), at: 0.300))
        stream.lifts(1)
        at = at + step
        stream.moves(2, 3, to: at)
        moves.absorb(recogniser.read(stream.report(), at: 0.320))
        at = at + step
        stream.moves(2, 3, to: at)
        stream.lands(1, at: at)
        moves.absorb(recogniser.read(stream.report(), at: 0.340))
        at = at + step
        stream.moves(1, 2, 3, to: at)
        let concluded = recogniser.read(stream.report(), at: 0.360)
        moves.absorb(concluded)

        #expect(concluded.ended.isEmpty)
        #expect(moves.displacements == [step * 4])
    }

    @Test func twoHandsMovingAreTwoMoves() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()

        stream.lands(1, 2, 3, on: 1)
        moves.absorb(recogniser.read(stream.report(on: 1), at: 0))
        stream.lands(4, 5, on: 2)
        moves.absorb(recogniser.read(stream.report(on: 2), at: 0.010))
        stream.moves(1, 2, 3, to: pastTheDrift, on: 1)
        var began = recogniser.read(stream.report(on: 1), at: 0.100)
        moves.absorb(began)
        stream.moves(4, 5, to: pastTheDrift, on: 2)
        let second = recogniser.read(stream.report(on: 2), at: 0.110)
        began += second
        moves.absorb(second)
        stream.lifts(1, 2, 3, on: 1)
        let ended = recogniser.read(stream.report(on: 1), at: 0.400)
        moves.absorb(ended)

        #expect(began.begun.map(\.fingers) == [3, 2])
        #expect(Set(began.begun.map(\.id)).count == 2)
        #expect(ended.ended.map(\.id) == [began.begun[0].id])
        #expect(moves.ids == [began.begun[1].id])
    }

    // MARK: - Ending

    @Test func theFirstFingerToLiftEndsItAtThatLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()

        stream.lands(1, 2, 3)
        moves.absorb(recogniser.read(stream.report(), at: 0))
        stream.moves(1, 2, 3, to: pastTheDrift)
        moves.absorb(recogniser.read(stream.report(), at: 0.100))
        stream.lifts(1)
        let afterLift = recogniser.read(stream.report(), at: 0.300)
        moves.absorb(afterLift)
        #expect(afterLift.ended.isEmpty)
        #expect(moves.count == 1)

        let gone = Instant(0.300) + Recogniser.dropoutInterval
        #expect(recogniser.deadline == gone)
        let ended = recogniser.read([], at: gone)
        moves.absorb(ended)
        #expect(ended.ended.map(\.fingers) == [3])
        #expect(ended.endings == [0.300])
        #expect(moves.isEmpty)

        stream.moves(2, 3, to: pastTheDrift + Displacement(dx: 10, dy: 0))
        stream.lifts(2, 3)
        let rest = recogniser.read(stream.report(), at: 0.500) + recogniser.everythingStillOwed()
        #expect(rest.begun.isEmpty)
        #expect(rest.ended.isEmpty)
    }

    @Test func theHandStopsMovingWhenItsFirstFingerLifts() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()

        stream.lands(1, 2, 3)
        moves.absorb(recogniser.read(stream.report(), at: 0))
        stream.moves(1, 2, 3, to: pastTheDrift)
        moves.absorb(recogniser.read(stream.report(), at: 0.100))
        stream.lifts(1)
        stream.moves(2, 3, to: pastTheDrift + Displacement(dx: 5, dy: 0))
        moves.absorb(recogniser.read(stream.report(), at: 0.300))

        #expect(moves.displacements == [Displacement(dx: 10, dy: 0)])
    }

    @Test func aHandLiftingWholeEndsItAtOnce() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.100)
        stream.lifts(1, 2, 3)
        let lifted = recogniser.read(stream.report(), at: 0.400)

        #expect(lifted.ended.map(\.fingers) == [3])
        #expect(lifted.endings == [0.400])
    }

    @Test func aHandLandedInAStaggerEndsAtItsFirstLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(3)
        _ = recogniser.read(stream.report(), at: 0.040)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.300)
        stream.lifts(1)
        _ = recogniser.read(stream.report(), at: 0.400)
        let ended = recogniser.read([], at: Instant(0.400) + Recogniser.dropoutInterval)

        #expect(ended.ended.map(\.fingers) == [3])
        #expect(ended.endings == [0.400])
    }

    @Test func aThumbSettlingBesideTheHandNeitherJoinsNorEndsIt() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var moves = Moves()

        stream.lands(1, 2, 3)
        moves.absorb(recogniser.read(stream.report(), at: 0))
        stream.moves(1, 2, 3, to: pastTheDrift)
        moves.absorb(recogniser.read(stream.report(), at: 0.100))
        stream.lands(9, at: thumb)
        var concluded = recogniser.read(stream.report(), at: 0.300)
        moves.absorb(concluded)
        stream.lifts(9)
        let afterThumbLift = recogniser.read(stream.report(), at: 0.600)
        concluded += afterThumbLift
        moves.absorb(afterThumbLift)
        let drained = recogniser.read([], at: 1)
        concluded += drained
        moves.absorb(drained)

        #expect(concluded.ended.isEmpty)
        #expect(moves.fingers == [3])
    }

    /// The hand may have lifted unreported in the gap.
    @Test func aGapEndsAMoveAtTheGap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.100)
        let gap = recogniser.read(.gap, at: 0.200)

        #expect(gap.ended.map(\.fingers) == [3])
        #expect(gap.endings == [0.200])
        #expect(recogniser.everythingStillOwed().ended.isEmpty)
    }

    @Test func aHandStillDownAfterAGapBeginsAMoveOfItsOwn() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let further = Displacement(dx: 1, dy: 0) * (Thresholds().drift.value + 1)

        stream.lands(1, 2, 3)
        var events = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        events += recogniser.read(stream.report(), at: 0.100)
        events += recogniser.read(.gap, at: 0.200)
        events += recogniser.read(stream.report(), at: 0.250)
        stream.moves(1, 2, 3, to: pastTheDrift + further)
        events += recogniser.read(stream.report(), at: 0.300)
        let order = events.compactMap { event -> String? in
            switch event {
            case .began: "began"
            case .ended: "ended"
            case .tapped, .strayed, .clicked, .fired, .moved: nil
            }
        }

        #expect(order == ["began", "ended", "began"])
        #expect(events.endings == [0.200])
    }

    @Test func aStopEndsAMoveAtTheStop() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.100)
        let stopped = recogniser.read(.stopped, at: 0.200)

        #expect(stopped.ended.map(\.fingers) == [3])
        #expect(stopped.endings == [0.200])
        #expect(recogniser.everythingStillOwed().ended.isEmpty)
    }

    /// Stamped where the trackpad went silent, before the glass forgets the fingers.
    @Test func aMoveOnATrackpadThatLeftEndsAtTheSweep() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.100)
        #expect(recogniser.read(.disconnected, at: 0.200).ended.isEmpty)

        let sweep = Instant(0.200) + Recogniser.dropoutInterval
        #expect(recogniser.deadline == sweep)
        let swept = recogniser.advance(to: sweep)

        #expect(swept.ended.map(\.fingers) == [3])
        #expect(swept.endings == [0.200])
        #expect(recogniser.everythingStillOwed().ended.isEmpty)
    }

    @Test func replacingTheThresholdsEndsAMoveUnderWay() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var wider = Thresholds()
        wider.drift = 20

        stream.lands(1, 2, 3)
        _ = recogniser.read(stream.report(), at: 0)
        stream.moves(1, 2, 3, to: pastTheDrift)
        _ = recogniser.read(stream.report(), at: 0.100)
        let replaced = recogniser.set(thresholds: wider)

        #expect(replaced.ended.map(\.fingers) == [3])
        #expect(replaced.endings == [0.100])
        stream.moves(1, 2, 3, to: middleOfTheGlass + Displacement(dx: 40, dy: 0))
        stream.lifts(1, 2, 3)
        let after = recogniser.read(stream.report(), at: 0.300) + recogniser.everythingStillOwed()
        #expect(after.begun.isEmpty)
        #expect(after.ended.isEmpty)
    }
}
