import Testing

import Recognition

/// The engine at its one door: samples in and a time, outcomes out; an empty read is time passing.
@Suite struct RecogniserTests {
    // MARK: - What a tap is

    @Test func threeFingersLandingAndLiftingTogetherAreOneTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, at: Position(x: 20, y: 20)), at: 0)
        _ = recogniser.read(stream.lands(2, at: Position(x: 30, y: 20)), at: 0.006)
        _ = recogniser.read(stream.lands(3, at: Position(x: 40, y: 20)), at: 0.012)
        _ = recogniser.read(stream.lifts(1), at: 0.070)
        _ = recogniser.read(stream.lifts(2), at: 0.076)
        let settled = recogniser.read(stream.lifts(3), at: 0.079)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [0.079])

        let fires = Instant(0.079) + Thresholds().multiTapInterval
        #expect(recogniser.nextRead == fires)
        #expect(recogniser.read([], at: fires).fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    @Test func contactsLandingFurtherApartThanTheIntervalAreNotOneTap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1), at: 0)
        _ = recogniser.read(stream.lands(2), at: 0.1)
        _ = recogniser.read(stream.lifts(1, 2), at: 0.15)

        #expect(recogniser.read([], at: 0.5).taps.isEmpty)
    }

    @Test func contactsLiftingFurtherApartThanTheIntervalAreNotOneTap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lifts(1), at: 0.05)
        _ = recogniser.read(stream.lifts(2), at: 0.14)

        #expect(recogniser.read([], at: 0.5).taps.isEmpty)
    }

    /// The whole of the palm rejection: a palm that landed long ago is not of the tap, and does not
    /// hold it back.
    @Test func aContactThatLandedLongAgoIsLeftOutOfTheTapBesideIt() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, at: Position(x: 20, y: 20)), at: 0)
        _ = recogniser.read(stream.lands(2, 3), at: 1.0)
        let settled = recogniser.read(stream.lifts(2, 3), at: 1.07)

        #expect(settled.taps.map(\.fingers) == [2])
    }

    @Test func contactsOnTwoTrackpadsNeverJoinTheSameTap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 1), down(2, on: 1), down(3, on: 2), down(4, on: 2)], at: 0)
        let settled = recogniser.read(
            [up(1, on: 1), up(2, on: 1), up(3, on: 2), up(4, on: 2)], at: 0.07
        )

        #expect(settled.taps.map(\.fingers) == [2, 2])
    }

    @Test func aLoneContactIsNeverATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1)], at: 0)
        _ = recogniser.read([up(1)], at: 0.05)

        #expect(recogniser.read([], at: 0.2).isEmpty)
    }

    @Test func aStrokeWhoseFingersStrayedPastTheDriftApartIsRefusedForTravel() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 36, y: 50)), up(2, at: Position(x: 64, y: 50))], at: 0.07
        )
        #expect(settled.taps.isEmpty)
        #expect(settled.fired.isEmpty)
        #expect(settled.refused.map(\.travel) == [Millimetres(4)])
    }

    @Test func aGroupHeldPastTheTapWindowIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        _ = recogniser.read([up(1), up(2)], at: 0.3)

        #expect(recogniser.read([], at: 0.5).isEmpty)
    }

    /// The window is the stroke's, never a finger's: staggered fingers are one stroke that can
    /// outlive it while each finger was down for less than a tap. A third finger lingers so the pad
    /// is not clear.
    @Test func aStaggeredStrokeThatOutlivesItsWindowNeitherPublishesNorHoldsTheCountBack() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lifts(1, 2), at: 0.050)
        let fires = Instant(0.050) + Thresholds().multiTapInterval

        _ = recogniser.read(stream.lands(3), at: 0.100)
        _ = recogniser.read(stream.lands(4, 5), at: 0.170)
        _ = recogniser.read(stream.lifts(3), at: 0.330)
        let counted = recogniser.read(stream.lifts(4), at: fires)
        let settled = recogniser.read(stream.lifts(5), at: 0.500) + recogniser.everythingStillOwed()

        #expect(counted.fired == [Gesture.taps(fingers: 2, count: 1)])
        #expect(settled.isEmpty)
    }

    /// A stroke that outlived the window and strayed apart says nothing: the window closing already
    /// showed no tap was coming, so a travel refusal would be a second reason.
    @Test func aStrokeThatOutlivedTheWindowAndStrayedApartIsSilentRatherThanRefused() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 36, y: 50)), up(2, at: Position(x: 64, y: 50))], at: 0.3
        )

        #expect(settled.isEmpty)
        #expect(recogniser.read([], at: 0.5).isEmpty)
    }

    /// Never synthesise a lift: lifts given to fingers left by a dead stream would read as a clean
    /// tap, the false fire that outranks every other failure.
    @Test func contactsLeftBehindByADeadStreamFireNothingEver() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2), down(3)], at: 0)

        #expect(recogniser.read([], at: 60).isEmpty)
        #expect(recogniser.nextRead == nil)
    }

    // MARK: - The dropout merge

    /// Inside the dropout interval, gone and back is one contact keeping its real landing and
    /// origin, so travel is measured from where the finger landed.
    @Test func aTouchReportedGoneAndBackInsideTheDropoutIntervalIsOneContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lands(1, at: Position(x: 79, y: 55)), at: 0.020)
        // Gone and back at the coordinate it last had: a re-issued touch is reported where it was.
        _ = recogniser.read(stream.lifts(1, at: Position(x: 79, y: 55)), at: 0.030)
        _ = recogniser.read(stream.lands(1, at: Position(x: 79, y: 55)), at: 0.050)

        #expect(recogniser.glass.contacts.count == 2)
        #expect(recogniser.glass.contacts.first?.landed == 0)
        #expect(recogniser.glass.contacts.first?.origin == middleOfTheGlass)

        let settled = recogniser.read(stream.lifts(1, 2), at: 0.070)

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

    // MARK: - The lift stated by omission

    /// A report lists every touch on the glass, so a missing one has left. Read once the dropout
    /// interval has closed, because until then the touch coming back would reopen the contact.
    @Test func aTouchLeftOutOfAReportHasLifted() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        _ = recogniser.read([down(2)], at: 0.050)
        _ = recogniser.read([down(2)], at: Instant(0.050) + Recogniser.dropoutInterval)

        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 2)])
    }

    @Test func aGroupWhoseLastLiftIsStatedByOmissionSettles() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)

        #expect(recogniser.read([up(1)], at: 0.050).taps.map(\.fingers) == [2])
    }

    /// A report is about one trackpad: pooling would lift a resting hand whenever another pad was
    /// touched.
    @Test func aReportAboutOneTrackpadSaysNothingAboutATouchOnAnother() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, on: 1), down(2, on: 2)], at: 0)
        _ = recogniser.read([down(1, on: 1)], at: 0.050)

        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 1), Touch(value: 2)])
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

    // MARK: - The hidden touch

    /// The trackpad hides a resting touch while other fingers land beside it, and reports it again
    /// as a fresh landing. A contact past the tap window is kept through that with its real
    /// landing, so no one-finger tap comes of it; two rounds, since the phantom fires when it is
    /// hidden again.
    @Test func aRestingTouchTheTrackpadStopsReportingComesBackAsItself() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))
        let fingersLand = [down(2, at: index), down(3, at: middle)]
        let fingersLift = [up(2, at: index), up(3, at: middle)]
        var settled: [Outcome] = []

        settled += recogniser.read([down(1, at: thumb)], at: 0)
        settled += recogniser.read(fingersLand + [up(1, at: thumb)], at: 0.320)
        // The finger never left: the engine holds it open for its touch to come back.
        #expect(recogniser.glass.contacts.map(\.touch)
            == [Touch(value: 1), Touch(value: 2), Touch(value: 3)])

        settled += recogniser.read(fingersLift + [down(1, at: thumb)], at: 0.440)
        let reopened = recogniser.glass.first { $0.contacts.map(\.touch) == [Touch(value: 1)] }
        #expect(reopened?.landed == 0)
        #expect(reopened?.tapWindowCloses == 0.250)

        settled += recogniser.read(fingersLand + [up(1, at: thumb)], at: 0.600)
        settled += recogniser.read(fingersLift + [down(1, at: thumb)], at: 0.700)
        settled += recogniser.everythingStillOwed()

        #expect(settled.taps.map(\.fingers) == [2, 2])
        #expect(settled.fired == [Gesture.taps(fingers: 2, count: 2)])
    }

    /// Only a younger contact can hide one: a resting thumb is older than every tap beside it, so
    /// merely being down must not hold a contact open.
    @Test func aContactThatLeavesWithNothingYoungerDownIsNotHidden() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (thumb, finger) = (Position(x: 20, y: 10), Position(x: 80, y: 80))

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(1, at: thumb), down(2, at: finger)], at: 0.100)
        _ = recogniser.read([down(1, at: thumb), up(2, at: finger)], at: 0.400)
        _ = recogniser.read([down(1, at: thumb), down(2, at: finger)], at: 0.520)

        let landed = recogniser.glass.contacts.first { $0.touch == Touch(value: 2) }
        #expect(landed?.landed == 0.520)
    }

    /// The fingers lifting does not restart the clock: a rolling tap's first finger is hidden like
    /// a thumb, and its next landing has to read as its own.
    @Test func aHiddenContactIsReleasedADropoutIntervalAfterItsOwnLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: index), down(3, at: middle), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([up(2, at: index), up(3, at: middle)], at: 0.440)
        _ = recogniser.read([down(1, at: thumb)], at: 0.500)

        #expect(recogniser.glass.contacts.map(\.landed) == [0.500])
    }

    @Test func aYoungContactTheTrackpadEndsWhenFingersLandIsJudgedLikeAnyOther() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (thumb, index) = (Position(x: 20, y: 10), Position(x: 80, y: 80))
        var settled: [Outcome] = []

        settled += recogniser.read([down(1, at: thumb)], at: 0)
        settled += recogniser.read([down(2, at: index), up(1, at: thumb)], at: 0.100)
        settled += recogniser.read([down(2, at: index)], at: 0.300)

        #expect(settled.taps.map(\.fingers) == [1])
    }

    @Test func aContactOnAnotherTrackpadHidesNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)

        _ = recogniser.read([down(1, at: thumb, on: 1)], at: 0)
        _ = recogniser.read([down(2, on: 2), up(1, at: thumb, on: 1)], at: 0.320)
        _ = recogniser.read([down(2, on: 2), down(1, at: thumb, on: 1)], at: 0.440)

        let landed = recogniser.glass.contacts.first { $0.touch == Touch(value: 1) }
        #expect(landed?.landed == 0.440)
    }

    @Test func aHiddenContactStaysHiddenForAsLongAsTheFingersStayDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (thumb, finger) = (Position(x: 20, y: 10), Position(x: 80, y: 80))

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: finger), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([down(2, at: finger)], at: 1.500)
        _ = recogniser.read([up(2, at: finger), down(1, at: thumb)], at: 2.000)

        // Asked of the thumb by name: the finger lifting in this report is on the glass too.
        #expect(recogniser.glass.contacts.first { $0.touch == Touch(value: 1) }?.landed == 0)
    }

    /// The stream hands a number out again once it is done with a touch.
    @Test func aTouchReportedFarFromItsHiddenContactIsAnotherFinger() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (thumb, finger) = (Position(x: 20, y: 10), Position(x: 80, y: 80))

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: finger), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([down(2, at: finger), down(1, at: Position(x: 40, y: 20))], at: 0.500)

        let landed = recogniser.glass.contacts.first { $0.touch == Touch(value: 1) }
        #expect(landed?.landed == 0.500)
    }

    /// Waiting would hold every action back while the hand stays on the glass.
    @Test func aHiddenContactDoesNotHoldBackTheCount() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))
        var settled: [Outcome] = []

        settled += recogniser.read([down(1, at: thumb)], at: 0)
        settled += recogniser.read([down(2, at: index), down(3, at: middle), up(1, at: thumb)], at: 0.320)
        settled += recogniser.read([up(2, at: index), up(3, at: middle), down(1, at: thumb)], at: 0.390)
        settled += recogniser.read([down(4, at: index), down(5, at: middle), up(1, at: thumb)], at: 0.500)
        #expect(settled.taps.map(\.fingers) == [2])

        let fires = Instant(0.390) + Thresholds().multiTapInterval
        #expect(recogniser.nextRead == fires)
        #expect(recogniser.read([], at: fires).fired == [Gesture.taps(fingers: 2, count: 1)])
    }

    // MARK: - The return that stays gone

    /// A resting touch the trackpad drops always comes back within the interval, so one that stays
    /// gone was lifted. The thumb of a five-finger tap outlasts the other four, and the next tap
    /// lands just after it leaves: read as a dropout of the old contact it would carry a stale
    /// landing and the second tap would come out one finger short.
    @Test func aTouchThatReturnsWithATapAndLeavesWithItForGoodIsOfThatTap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        var settled: [Outcome] = []

        settled += recogniser.read(stream.lands(1, 2, 3, 4, 5), at: 0)
        settled += recogniser.read(stream.lifts(1, 2, 3, 4), at: 0.045)
        settled += recogniser.read(stream.lifts(5), at: 0.500)
        settled += recogniser.read(stream.lands(1, 2, 3, 4, 5), at: 0.515)
        settled += recogniser.read(stream.lifts(1, 2, 3, 4, 5), at: 0.545)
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

        settled += recogniser.read(stream.lands(1, 2, 3, 4, 5), at: 0)
        settled += recogniser.read(stream.lifts(1, 2, 3, 4), at: 0.045)
        settled += recogniser.read(stream.lifts(5), at: 0.500)
        settled += recogniser.read(stream.lands(1, 2, 3, 4, 5), at: 0.515)
        settled += recogniser.read(stream.lifts(2, 3, 4, 5), at: 0.545)
        #expect(recogniser.nextRead == Instant(0.545) + Recogniser.dropoutInterval)

        settled += recogniser.read([], at: 1.000)
        #expect(settled.taps.map(\.fingers) == [4, 3])

        settled += recogniser.read(stream.lifts(1), at: 1.500)
        settled += recogniser.everythingStillOwed()
        #expect(settled.taps.map(\.fingers) == [4, 3])
    }

    // MARK: - Counting a gesture

    /// The gesture's clock starts when the fingers left, never when the group settled: from the
    /// settle the second tap would start a second count.
    ///
    /// A companion stays down, or the two instants would be the same and any trace would pass.
    @Test func theMultiTapIntervalIsCountedFromTheLiftAndNotFromTheSettle() {
        let thresholds = Thresholds()
        var recogniser = Recogniser(thresholds: thresholds)
        var stream = Reporting()
        let held: Double = 0.070

        let firstLift = Instant(thresholds.togetherInterval + 0.090)
        _ = recogniser.read(stream.lands(1, 2), at: firstLift - held)
        _ = recogniser.read(stream.lifts(1, 2), at: firstLift)

        // Just inside the deadline: a read settles what fell due before taking what arrived.
        let joining = firstLift + thresholds.multiTapInterval - 0.005
        _ = recogniser.read(stream.lands(3, 4, 5), at: joining - held)
        _ = recogniser.read(stream.lifts(3, 4), at: joining)

        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 2, count: 2)])
    }

    @Test func aTapOfAnotherFingerCountDisplacesTheGestureBeingCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var tapping = Tapping()

        var answered = tapping.tap(2, landing: 0, lifting: 0.070, through: &recogniser)
        answered += tapping.tap(3, landing: 0.200, lifting: 0.270, through: &recogniser)
        answered += recogniser.everythingStillOwed()

        #expect(answered.fired == [Gesture.taps(fingers: 2, count: 1), Gesture.taps(fingers: 3, count: 1)])
    }

    /// The count carries its trackpad, so the same finger count on the other pad displaces it.
    @Test func aTapOnTheOtherTrackpadDisplacesTheGestureBeingCounted() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var tapping = Tapping()

        var answered = tapping.tap(2, landing: 0, lifting: 0.070, on: 1, through: &recogniser)
        answered += tapping.tap(2, landing: 0.200, lifting: 0.270, on: 2, through: &recogniser)
        answered += recogniser.everythingStillOwed()

        #expect(answered.fired == [Gesture.taps(fingers: 2, count: 1), Gesture.taps(fingers: 2, count: 1)])
    }

    /// Without the wait this is two single taps, running the single-tap action twice.
    ///
    /// A finger rests throughout, which is what leaves a group settling at all.
    @Test func theCountWaitsForAGroupThatCouldStillJoinIt() {
        let thresholds = Thresholds()
        var recogniser = Recogniser(thresholds: thresholds)
        var stream = Reporting()
        let held: Double = 0.070

        _ = recogniser.read(stream.lands(9), at: 0)

        let firstLift = Instant(thresholds.togetherInterval + 0.090)
        _ = recogniser.read(stream.lands(1, 2), at: firstLift - held)
        _ = recogniser.read(stream.lifts(1, 2), at: firstLift)

        // Lifting just inside the deadline, so this group is still settling when the count falls
        // due.
        let deadline = firstLift + thresholds.multiTapInterval
        _ = recogniser.read(stream.lands(3, 4), at: deadline - 0.005 - held)
        _ = recogniser.read(stream.lifts(3, 4), at: deadline - 0.005)

        #expect(recogniser.read([], at: deadline).fired.isEmpty)
        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 2, count: 2)])
    }

    // MARK: - The readings

    /// A lone contact is a stroke with a window, since one finger can be a tap; `nil` means it can
    /// never be one.
    @Test func aContactOnItsOwnIsAStrokeWithAWindow() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1)], at: 0)

        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250])
    }

    /// One window per stroke: the cap runs from the group's first landing, not any one finger's
    /// life.
    @Test func aStrokesWindowClosesATapWindowAfterItsFirstLanding() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1), at: 0)
        _ = recogniser.read(stream.lands(2), at: 0.006)

        #expect(recogniser.glass.map(\.fingers) == [2])
        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250])
    }

    /// Losing a member does not restart the clock for the ones left.
    @Test func aCompanionKeepsItsWindowWhenTheContactBesideItLeaves() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lifts(1), at: 0.05)
        _ = recogniser.read(stream.lands(2), at: Instant(0.05) + Recogniser.dropoutInterval)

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

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lifts(1), at: 0.050)
        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 1), Touch(value: 2)])

        _ = recogniser.read(stream.lands(2), at: Instant(0.050) + Recogniser.dropoutInterval)
        #expect(recogniser.glass.contacts.map(\.touch) == [Touch(value: 2)])
    }

    /// The wait is asked for only while a companion (a contact that landed with the group) is
    /// down.
    @Test func aLiftedContactWaitsADropoutIntervalWhileACompanionIsStillDown() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.nextRead == nil)

        _ = recogniser.read(stream.lifts(1), at: 0.050)
        _ = recogniser.read(stream.lifts(2), at: 0.079)
        #expect(recogniser.nextRead == Instant(0.079) + Recogniser.dropoutInterval)

        let settled = recogniser.read(stream.lifts(3), at: 0.100)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [0.100])
        #expect(recogniser.nextRead == Instant(0.100) + Thresholds().multiTapInterval)
    }

    /// A group that lifted whole is final at its last lift, so a resting palm does not hold a tap
    /// back.
    @Test func aGroupThatLiftedWholeSettlesAtItsLastLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let palm = Position(x: 130, y: 20)
        let fingers = [down(1, at: Position(x: 60, y: 80)), down(2, at: Position(x: 80, y: 80)), down(3, at: Position(x: 100, y: 80))]

        _ = recogniser.read([down(9, at: palm)], at: 0)
        _ = recogniser.read(fingers + [down(9, at: palm)], at: 1.000)
        let settled = recogniser.read([up(1, at: Position(x: 60, y: 80)), up(2, at: Position(x: 80, y: 80)), up(3, at: Position(x: 100, y: 80)), down(9, at: palm)], at: 1.070)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.instants == [1.070])
    }

    /// A group that lifted whole has been judged, so a member landing again is a new contact: read
    /// as a dropout, a thumb lifting between taps would make every later tap count one finger
    /// short.
    @Test func aMemberOfAGroupThatLiftedWholeLandingAgainIsANewContact() {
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

    @Test func aBrushStillDownWhenTheFingersLiftHoldsNothingBack() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3, 4) + stream.lands(9, at: Self.brush), at: 0)
        let settled = recogniser.read(stream.lifts(1, 2, 3, 4), at: 0.060)
        let later = recogniser.read(stream.lifts(9), at: 0.300) + recogniser.everythingStillOwed()

        #expect(settled.taps.map(\.fingers) == [4])
        #expect(settled.instants == [0.060])
        #expect(later.taps.isEmpty)
        #expect(later.refused.map(\.travel).isEmpty)
    }

    // MARK: - The palm guard

    /// The whole of the palm guard: a brush along the bottom or a side edge is left out of the tap
    /// and holds nothing back.
    @Test(arguments: [brush, Position(x: 2, y: 40), Position(x: 154, y: 40)])
    func aBrushLandingInTheGuardWithFourFingersSettlesAFourFingerTap(_ brush: Position) {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3, 4) + stream.lands(9, at: brush), at: 0)
        let settled = recogniser.read(stream.lifts(1, 2, 3, 4, 9), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [4])
        #expect(settled.instants == [0.060])
    }

    /// A healed dropout keeps the landing origin; read as a landing where it came back, a brush
    /// rolling inward would be a finger that landed with the tap.
    @Test func aBrushThatLiftsAndLandsAgainInsideOneTapIsIgnoredEveryTime() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3, 4) + stream.lands(9, at: Self.brush), at: 0)
        _ = recogniser.read(stream.lifts(9), at: 0.030)
        _ = recogniser.read(stream.lands(9, at: Position(x: 120, y: 12)), at: 0.050)
        let settled = recogniser.read(stream.lifts(1, 2, 3, 4, 9), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [4])
        #expect(settled.instants == [0.060])
    }

    /// Where a contact landed decides, never where it is now.
    @Test func aContactThatLandsInTheGuardAndSlidesOutStaysOut() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3, 4) + stream.lands(9, at: Self.brush), at: 0)
        _ = recogniser.read(stream.lands(9, at: Position(x: 120, y: 30)), at: 0.030)
        let settled = recogniser.read(stream.lifts(1, 2, 3, 4, 9), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [4])
        #expect(settled.refused.map(\.travel).isEmpty)
    }

    /// Read as a lift, a short drag towards the edge would settle as a tap.
    @Test func aContactThatLandsOutsideTheGuardAndSlidesInIsAStrokeLikeAnyOther() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1) + stream.lands(2, at: Position(x: 120, y: 10)), at: 0)
        let settled = recogniser.read(stream.lifts(1) + stream.lifts(2, at: Self.brush), at: 0.060)

        #expect(settled.taps.isEmpty)
        #expect(settled.fired.swipes == [.swipe(fingers: 2, .down)])
        #expect(settled.refused.isEmpty)
    }

    /// A guarded contact's origin is what guards it, so a rested brush returning further in must
    /// not get a new one.
    @Test func aRestedBrushThatComesBackFurtherInWithATapStaysOut() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()
        var settled: [Outcome] = []

        settled += recogniser.read(stream.lands(9, at: Self.brush), at: 0)
        settled += recogniser.read(stream.lifts(9), at: 0.300)
        settled += recogniser.read(
            stream.lands(1, 2, 3, 4) + stream.lands(9, at: Position(x: 120, y: 12)), at: 0.350)
        settled += recogniser.read(stream.lifts(1, 2, 3, 4, 9), at: 0.400)
        settled += recogniser.everythingStillOwed()

        #expect(settled.taps.map(\.fingers) == [4])
        #expect(settled.fired == [Gesture.taps(fingers: 4, count: 1)])
    }

    /// It is never a one-finger tap, so a double tap with a brush after it still fires as a double.
    @Test func aLoneGuardedContactPublishesNothingAndLeavesADoubleTapCounting() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var tapping = Tapping()
        var stream = Reporting()
        var settled: [Outcome] = []

        settled += tapping.tap(3, landing: 0, lifting: 0.050, through: &recogniser)
        settled += tapping.tap(3, landing: 0.200, lifting: 0.250, through: &recogniser)
        settled += recogniser.read(stream.lands(9, at: Self.brush), at: 0.300)
        settled += recogniser.read(stream.lifts(9), at: 0.350)
        settled += recogniser.everythingStillOwed()

        #expect(settled.taps.map(\.fingers) == [3, 3])
        #expect(settled.fired == [Gesture.taps(fingers: 3, count: 2)])
    }

    /// A guarded contact never had a window to run out, so its stroke has none and draws unlit; its
    /// own stroke, since a guarded contact joins nothing.
    @Test func aGuardedContactOnTheGlassIsAStrokeWithNoWindow() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1) + stream.lands(9, at: Self.brush), at: 0)

        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250, nil])
    }

    @Test func withTheGuardOffABrushIsAFingerAndLights() {
        var off = Thresholds()
        off.isPalmGuardOn = false
        var recogniser = Recogniser(thresholds: off)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3, 4) + stream.lands(9, at: Self.brush), at: 0)
        #expect(recogniser.glass.map(\.fingers) == [5])
        #expect(recogniser.glass.map(\.tapWindowCloses) == [0.250])

        let settled = recogniser.read(stream.lifts(1, 2, 3, 4, 9), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [5])
    }

    @Test func theGuardIsMeasuredFromEachTrackpadsOwnEdges() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting(sizes: [2: Size(millimetresWide: 100, high: 80)])
        let nearTheNarrowPadsRightEdge = Position(x: 95, y: 40)

        _ = recogniser.read(
            stream.lands(1, 2, at: Position(x: 50, y: 40), on: 1)
                + stream.lands(3, at: nearTheNarrowPadsRightEdge, on: 1), at: 0)
        _ = recogniser.read(
            stream.lands(4, 5, at: Position(x: 50, y: 40), on: 2)
                + stream.lands(6, at: nearTheNarrowPadsRightEdge, on: 2), at: 0)
        let settled = recogniser.read(
            stream.lifts(1, 2, 3, on: 1) + stream.lifts(4, 5, 6, on: 2), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [3, 2])
    }

    /// The side guard stops at half the trackpad's height: a finger placed high beside an edge is a
    /// finger.
    @Test func aContactHighOnTheSideIsAFinger() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2) + stream.lands(3, at: Position(x: 2, y: 80)), at: 0)
        let settled = recogniser.read(stream.lifts(1, 2, 3), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [3])
    }

    @Test func theTopEdgeIsNotGuarded() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2) + stream.lands(3, at: Position(x: 78, y: 108)), at: 0)
        let settled = recogniser.read(stream.lifts(1, 2, 3), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [3])
    }

    private static let brush = Position(x: 120, y: 2)

    /// The guard switched on; it ships off, so every test of it says so.
    private static var guarded: Thresholds {
        var thresholds = Thresholds()
        thresholds.isPalmGuardOn = true
        return thresholds
    }

    // MARK: - Multiple taps off

    /// The whole of the switch: with it off an accepted tap is a gesture of one tap at its own
    /// lift, answered in the very read that accepted it, with nothing left counting.
    @Test func withMultipleTapsOffATapIsASingleTapGestureAtItsLift() {
        var recogniser = Recogniser(thresholds: Self.singles)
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
        var recogniser = Recogniser(thresholds: Self.singles)
        var tapping = Tapping()

        var answered = tapping.tap(3, landing: 0, lifting: 0.070, through: &recogniser)
        answered += tapping.tap(3, landing: 0.200, lifting: 0.270, through: &recogniser)
        answered += recogniser.everythingStillOwed()

        #expect(answered.fired == [Gesture.taps(fingers: 3, count: 1), Gesture.taps(fingers: 3, count: 1)])
        #expect(answered.instants == [0.070, 0.070, 0.270, 0.270])
    }

    @Test func withMultipleTapsOffATapOnTheOtherTrackpadIsItsOwnSingle() {
        var recogniser = Recogniser(thresholds: Self.singles)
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
        recogniser.set(thresholds: Self.singles)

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
        recogniser.set(thresholds: Self.singles)
        let answered = tapping.tap(3, landing: 0.200, lifting: 0.270, through: &recogniser)

        #expect(answered.fired == [Gesture.taps(fingers: 3, count: 1), Gesture.taps(fingers: 3, count: 1)])
        #expect(answered.instants == [0.270, 0.270, 0.270])
        #expect(recogniser.pending == nil)
    }

    /// The switch decides only what happens after a tap is accepted, never what a tap is.
    @Test func withMultipleTapsOffEveryRefusalAndTheGuardReadTheSame() {
        var singles = Self.guarded
        singles.isMultiTapOn = false
        var recogniser = Recogniser(thresholds: singles)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, at: Position(x: 40, y: 50)) + stream.lands(2, at: Position(x: 60, y: 50)), at: 0)
        let strayed = recogniser.read(
            stream.lifts(1, at: Position(x: 36, y: 50)) + stream.lifts(2, at: Position(x: 64, y: 50)), at: 0.070
        )
        #expect(strayed.refused.map(\.travel) == [Millimetres(4)])
        #expect(strayed.fired.isEmpty)

        _ = recogniser.read(stream.lands(3, 4), at: 1)
        _ = recogniser.read(stream.lifts(3, 4), at: 1.300)
        #expect(recogniser.everythingStillOwed().isEmpty)

        _ = recogniser.read(stream.lands(5, 6, 7, 8) + stream.lands(9, at: Self.brush), at: 2)
        let brushed = recogniser.read(stream.lifts(5, 6, 7, 8, 9), at: 2.060)
        #expect(brushed.taps.map(\.fingers) == [4])
        #expect(brushed.fired == [Gesture.taps(fingers: 4, count: 1)])
    }

    /// Multiple taps switched off; they ship on, so every test of the switch says so.
    private static var singles: Thresholds {
        var thresholds = Thresholds()
        thresholds.isMultiTapOn = false
        return thresholds
    }

    // MARK: - Swiping

    /// Fired in the read that carries the centroid past the drift, fingers still down; exactly at
    /// the drift is still a tap's allowance. Lifting afterwards publishes nothing: the stroke was
    /// answered.
    @Test(arguments: [
        (Displacement(dx: 1, dy: 0), Direction.right), (Displacement(dx: -1, dy: 0), Direction.left),
        (Displacement(dx: 0, dy: 1), Direction.up), (Displacement(dx: 0, dy: -1), Direction.down),
    ])
    func fingersThatGoPastTheDriftOneWayWhileDownAreASwipe(_ way: Displacement, _ direction: Direction) {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let drift = Thresholds().drift.value
        let atTheDrift = middleOfTheGlass.moved(by: way, times: drift)
        let past = middleOfTheGlass.moved(by: way, times: drift + 0.5)

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.read(stream.lands(1, 2, 3, at: atTheDrift), at: 0.030).isEmpty)
        let swiped = recogniser.read(stream.lands(1, 2, 3, at: past), at: 0.060)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, direction)])
        #expect(swiped.instants == [0.060])
        #expect(recogniser.glass.contacts.count == 3)

        #expect(recogniser.read(stream.lifts(1, 2, 3), at: 0.090).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// A fast swipe lifts its fingers one at a time; the swipe fires with the count that landed.
    @Test func aFingerThatLiftsBeforeTheCrossingIsStillOfTheSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let partWay = middleOfTheGlass.moved(by: Displacement(dx: 0, dy: 2))
        let past = middleOfTheGlass.moved(by: Displacement(dx: 0, dy: 10))

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.read(stream.lands(1, 2, 3, at: partWay), at: 0.045).isEmpty)
        #expect(recogniser.read(stream.lifts(1), at: 0.060).isEmpty)
        let swiped = recogniser.read(stream.lands(2, 3, at: past), at: 0.075)

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .up)])
        #expect(recogniser.read(stream.lifts(2, 3), at: 0.090).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// It has settled on its own by then, here as a tap of one: the far side of the dropout
    /// interval.
    @Test func aFingerGoneLongerThanTheDropoutIntervalBeforeTheCrossingIsNotOfTheSwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let past = middleOfTheGlass.moved(by: Displacement(dx: 0, dy: 10))

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.read(stream.lifts(1), at: 0.060).isEmpty)
        let settled = recogniser.read([], at: 0.060 + Recogniser.dropoutInterval)
        #expect(settled.taps.map(\.fingers) == [1])

        let swiped = recogniser.read(stream.lands(2, 3, at: past), at: 0.200)
        #expect(swiped.fired == [Gesture.swipe(fingers: 2, .up)])
        #expect(recogniser.read(stream.lifts(2, 3), at: 0.230).isEmpty)
        // The lone tap's gesture is still counting, as a swipe leaves any counted gesture.
        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 1, count: 1)])
    }

    /// A swipe whose last finger lifts in the report that crosses the drift is still a swipe: a
    /// travel refusal would make the fastest swipes the ones that do nothing.
    @Test func aSwipeThatCrossesAsItsLastFingerLiftsStillFires() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let partWay = middleOfTheGlass.moved(by: Displacement(dx: -2, dy: 0))
        let past = middleOfTheGlass.moved(by: Displacement(dx: -10, dy: 0))

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.read(stream.lands(1, 2, 3, at: partWay), at: 0.030).isEmpty)
        let lifted = recogniser.read(stream.lifts(1, 2, 3, at: past), at: 0.045)

        #expect(lifted.fired == [Gesture.swipe(fingers: 3, .left)])
        #expect(lifted.refused.isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    /// A hand that swiped is never hidden: a thumb returning as the fingers lift looks like a
    /// hidden touch coming back, but the fingers moved together, so they left and the next swipe is
    /// new.
    @Test func aThumbReturningAsASwipeLiftsDoesNotHideItsFingers() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let thumb = Position(x: 30, y: 15)
        let thumbAgain = thumb.moved(by: Displacement(dx: 0, dy: 12))
        let past = middleOfTheGlass.moved(by: Displacement(dx: -10, dy: 0))
        let further = past.moved(by: Displacement(dx: -10, dy: 0))

        _ = recogniser.read(stream.lands(9, at: thumb), at: 0)
        _ = recogniser.read(stream.lands(1, 2, 3) + stream.lifts(9), at: 1)
        _ = recogniser.read(stream.lands(1, 2, 3, at: past), at: 1.3)
        _ = recogniser.read(stream.lifts(1, 2, 3) + stream.lands(9, at: thumbAgain), at: 1.4)
        _ = recogniser.read(stream.lands(1, 2, 3, at: past) + stream.lifts(9), at: 2)
        let again = recogniser.read(stream.lands(1, 2, 3, at: further), at: 2.3)

        #expect(again.fired == [Gesture.swipe(fingers: 3, .left)])
    }

    /// A lone contact that swiped can still be hidden: a resting thumb's report drifts on each
    /// return, and if it were unhideable every later return would land as a new contact.
    @Test func aThumbThatDriftedIntoASwipeOfOneIsStillHidden() {
        var wide = Thresholds()
        wide.tapWindow = 0.5
        var recogniser = Recogniser(thresholds: wide)
        var stream = Reporting()
        let thumb = Position(x: 30, y: 15)
        let past = middleOfTheGlass.moved(by: Displacement(dx: -10, dy: 0))
        var outcomes: [Outcome] = []

        _ = recogniser.read(stream.lands(9, at: thumb), at: 0)
        _ = recogniser.read(stream.lands(1, 2, 3) + stream.lifts(9), at: 1)
        _ = recogniser.read(stream.lands(1, 2, 3, at: past), at: 1.2)
        _ = recogniser.read(stream.lifts(1, 2, 3) + stream.lands(9, at: thumb), at: 1.3)
        let drifted = recogniser.read(stream.lands(9, at: thumb.moved(by: Displacement(dx: 0, dy: 7))), at: 1.5)
        #expect(drifted.fired == [Gesture.swipe(fingers: 1, .up)])

        _ = recogniser.read(stream.lands(1, 2, 3) + stream.lifts(9), at: 2)
        _ = recogniser.read(stream.lands(1, 2, 3, at: past), at: 2.2)
        outcomes += recogniser.read(stream.lifts(1, 2, 3) + stream.lands(9, at: thumb.moved(by: Displacement(dx: 0, dy: 3))), at: 2.3)
        outcomes += recogniser.read(stream.lands(9, at: thumb.moved(by: Displacement(dx: 0, dy: 7))), at: 2.5)
        outcomes += recogniser.read(stream.lands(1, 2, 3) + stream.lifts(9), at: 2.6)
        outcomes += recogniser.read(stream.lifts(1, 2, 3, at: past), at: 2.9)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.refused.isEmpty)
        #expect(outcomes.fired.swipes == [Gesture.swipe(fingers: 3, .left)])
    }

    @Test func aDiagonalSwipeReadsAsTheAxisItWentFurtherAlong() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        let mostlyRight = middleOfTheGlass.moved(by: Displacement(dx: 12, dy: 8))
        #expect(recogniser.read(stream.lands(1, 2, 3, at: mostlyRight), at: 0.050).fired
            == [Gesture.swipe(fingers: 3, .right)])

        _ = recogniser.read(stream.lifts(1, 2, 3), at: 0.080)
        _ = recogniser.read(stream.lands(4, 5, 6), at: 1)
        let mostlyUp = middleOfTheGlass.moved(by: Displacement(dx: -8, dy: 12))
        #expect(recogniser.read(stream.lands(4, 5, 6, at: mostlyUp), at: 1.050).fired
            == [Gesture.swipe(fingers: 3, .up)])
    }

    /// Every member remembers the swipe, so a regrouping cannot lose it.
    @Test func aSwipeFiresOnceAndTheStrokeSaysNothingMore() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        let swiped = recogniser.read(
            stream.lands(1, 2, 3, at: middleOfTheGlass.moved(by: Displacement(dx: 15, dy: 0))), at: 0.050
        )
        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .right)])

        let turned = middleOfTheGlass.moved(by: Displacement(dx: 15, dy: 40))
        #expect(recogniser.read(stream.lands(1, 2, 3, at: turned), at: 0.100).isEmpty)
        #expect(recogniser.read(stream.lifts(1), at: 0.120).isEmpty)
        #expect(recogniser.read(stream.lands(2, 3, at: turned.moved(by: Displacement(dx: 0, dy: 20))), at: 0.150).isEmpty)
        #expect(recogniser.read(stream.lifts(2, 3), at: 0.200).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func aStrokeThatMovedTogetherExactlyTheDriftIsATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let atTheDrift = middleOfTheGlass.moved(by: Displacement(dx: Thresholds().drift, dy: 0))

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.read(stream.lands(1, 2, 3, at: atTheDrift), at: 0.030).isEmpty)
        let settled = recogniser.read(stream.lifts(1, 2, 3), at: 0.060)

        #expect(settled.taps.map(\.fingers) == [3])
        #expect(settled.refused.isEmpty)
        #expect(settled.fired.isEmpty)
    }

    /// A swipe neither joins nor displaces the gesture being counted.
    @Test func aSwipeLeavesTheCountedGestureStanding() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        let tapped = recogniser.read(stream.lifts(1, 2, 3), at: 0.070)
        #expect(tapped.taps.map(\.fingers) == [3])
        let counted = recogniser.pending

        _ = recogniser.read(stream.lands(4, 5, 6), at: 0.150)
        let swiped = recogniser.read(
            stream.lands(4, 5, 6, at: middleOfTheGlass.moved(by: Displacement(dx: -15, dy: 0))), at: 0.200
        )
        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .left)])
        #expect(recogniser.pending == counted)

        _ = recogniser.read(stream.lifts(4, 5, 6), at: 0.250)
        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    /// A stroke that swiped holds no count back: it was answered while down, so it cannot be the
    /// joining tap however soon it lifted.
    @Test func aStrokeThatSwipedHoldsNoCountBack() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        _ = recogniser.read(stream.lifts(1, 2, 3), at: 0.070)
        let fires = Instant(0.070) + Thresholds().multiTapInterval

        _ = recogniser.read(stream.lands(4, at: Position(x: 20, y: 20)), at: 0.100)
        _ = recogniser.read(stream.lands(5), at: 0.200)
        let swiped = recogniser.read(
            stream.lands(5, at: middleOfTheGlass.moved(by: Displacement(dx: -15, dy: 0))), at: 0.250
        )
        #expect(swiped.fired == [Gesture.swipe(fingers: 1, .left)])
        _ = recogniser.read(stream.lifts(5), at: fires - Recogniser.dropoutInterval / 2)

        #expect(recogniser.nextRead == fires)
        #expect(recogniser.read([], at: fires).fired == [Gesture.taps(fingers: 3, count: 1)])
    }

    @Test func aSwipeThatHesitatesBeforeMovingStillFires() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        #expect(recogniser.read(stream.lands(1, 2, 3), at: 0.500).isEmpty)
        let swiped = recogniser.read(
            stream.lands(1, 2, 3, at: middleOfTheGlass.moved(by: Displacement(dx: 0, dy: -15))), at: 0.550
        )

        #expect(swiped.fired == [Gesture.swipe(fingers: 3, .down)])
        #expect(recogniser.read(stream.lifts(1, 2, 3), at: 0.600).isEmpty)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    @Test func twoFingersSwipeLikeAnyOtherCount() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        let swiped = recogniser.read(
            stream.lands(1, 2, at: middleOfTheGlass.moved(by: Displacement(dx: 0, dy: 15))), at: 0.050
        )

        #expect(swiped.fired == [Gesture.swipe(fingers: 2, .up)])
    }

    @Test func aContactThatLandedInTheGuardNeverSwipes() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, at: Self.brush), at: 0)
        let slid = recogniser.read(
            stream.lands(1, at: Self.brush.moved(by: Displacement(dx: 30, dy: 0))), at: 0.050
        )

        #expect(slid.isEmpty)
        _ = recogniser.read(stream.lifts(1), at: 0.080)
        #expect(recogniser.everythingStillOwed().isEmpty)
    }

    // MARK: - The numbers dropped

    /// What the glass holds is keyed on numbers the stream has dropped, so it goes unjudged.
    @Test func forgettingTheGlassDropsEveryStrokeWithoutJudgingOne() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        recogniser.forgetTheGlass()

        #expect(recogniser.glass.isEmpty)
        #expect(recogniser.nextRead == nil)
        #expect(recogniser.read([], at: 1).isEmpty)
    }

    /// A lift under a number the glass never had carries no landing; read as a contact, it would
    /// land and lift at once and be a tap of every resting finger.
    @Test func aLiftOfATouchTheGlassNeverHadIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        let reissued = recogniser.read([up(1), up(2), up(3)], at: 0)
        let resting = recogniser.read([down(1), down(2), down(3)], at: 0.002)
        let later = recogniser.read([], at: 1)

        #expect((reissued + resting + later).taps.isEmpty)
        #expect(recogniser.glass.flatMap(\.contacts).count == 3)
    }

    // MARK: - A trackpad leaving

    /// macOS reports the resting fingers once more, then ends them: a rest that long was never a
    /// tap.
    @Test func aHandRestingWhenAnotherTrackpadLeavesIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3), at: 0)
        recogniser.trackpadLeft(at: 5)
        let reported = recogniser.read(stream.lands(1, 2, 3), at: 5.004)
        let ended = recogniser.read(stream.lifts(1, 2, 3), at: 5.014)
        let later = recogniser.read([], at: 6)

        #expect((reported + ended + later).taps.isEmpty)
    }

    /// macOS does not say which trackpad left: the one silent for a dropout interval is it, and
    /// what it held goes unjudged.
    @Test func whatTheTrackpadThatLeftWasHoldingIsForgottenUnjudged() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lands(3, on: 2), at: 0.95)
        recogniser.trackpadLeft(at: 1)
        _ = recogniser.read([down(1), down(2)], at: 1.005)

        let sweep = Instant(1) + Recogniser.dropoutInterval
        #expect(recogniser.nextRead == sweep)
        let settled = recogniser.read([], at: sweep)

        #expect(settled.taps.isEmpty)
        #expect(recogniser.glass.flatMap(\.contacts).map(\.trackpad.value) == [1, 1])
    }

    // MARK: - Time, and thresholds

    /// A machine that sleeps in the timer's window fires it late with an instant already behind
    /// handled reports. Without clamping, a lift is stamped before its own landing and a tap comes
    /// out with a negative duration.
    @Test func timeNeverRunsBackwards() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 1.0)

        #expect(recogniser.read([up(1), up(2)], at: 0.5).taps.map(\.lifted) == [1.0])
    }

    @Test func aThresholdChangeReachesAGroupAlreadyInFlight() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1), at: 0)
        _ = recogniser.read(stream.lands(2), at: 0.100)

        var loosened = Thresholds()
        loosened.togetherInterval = 0.150
        recogniser.set(thresholds: loosened)
        #expect(recogniser.read(stream.lifts(1, 2), at: 0.150).taps.map(\.fingers) == [2])
    }
}

// MARK: - Authoring

private func down(
    _ touch: Int, at position: Position = middleOfTheGlass, on trackpad: Int = 1
) -> Sample {
    Sample(
        touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
        position: position, phase: .down, size: corpusSize
    )
}

private func up(
    _ touch: Int, at position: Position = middleOfTheGlass, on trackpad: Int = 1
) -> Sample {
    Sample(
        touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
        position: position, phase: .lifted, size: corpusSize
    )
}

/// Whole taps, one line each. A fresh touch number per finger, as the stream gives: a reused number
/// would bring the dropout merge into tests not about it.
private struct Tapping {
    private var last = 0

    /// Nothing here is discardable: a clear pad settles its tap in the very read that lifts it.
    mutating func tap(
        _ fingers: Int, landing: Instant, lifting: Instant, on trackpad: Int = 1,
        through recogniser: inout Recogniser
    ) -> [Outcome] {
        let touches = (0 ..< fingers).map { _ -> Int in
            last += 1
            return last
        }
        return recogniser.read(touches.map { down($0, on: trackpad) }, at: landing)
            + recogniser.read(touches.map { up($0, on: trackpad) }, at: lifting)
    }
}
