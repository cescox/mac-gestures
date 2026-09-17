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

    @Test func aGroupThatStrayedPastTheTravelCapIsASwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 60, y: 50)), up(2, at: Position(x: 80, y: 50))], at: 0.07
        )
        #expect(settled.taps.isEmpty)
        #expect(settled.refused.map(\.travel) == [Millimetres(20)])
    }

    /// A hold, unlike a swipe, publishes nothing at all.
    @Test func aGroupHeldPastTheDurationCapIsNotATap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)
        _ = recogniser.read([up(1), up(2)], at: 0.3)

        #expect(recogniser.read([], at: 0.5).isEmpty)
    }

    /// A group that broke both caps says nothing: its window closed under the fingers, so a swipe
    /// answered afterwards would give a second reason for the same refusal.
    @Test func aGroupThatBrokeBothCapsIsSilentRatherThanASwipe() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2, at: Position(x: 60, y: 50))], at: 0)
        let settled = recogniser.read(
            [up(1, at: Position(x: 60, y: 50)), up(2, at: Position(x: 80, y: 50))], at: 0.3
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

        #expect(recogniser.glass.count == 2)
        #expect(recogniser.glass.first?.landed == 0)
        #expect(recogniser.glass.first?.origin == middleOfTheGlass)

        let settled = recogniser.read(stream.lifts(1, 2), at: 0.070)

        #expect(settled.taps.map(\.fingers) == [2])
        #expect(settled.taps.first?.travel == Millimetres(1))
        #expect(settled.taps.first?.duration == 0.070)
    }

    /// Touch 2 stays down: a lone contact on a clearing trackpad settles at its own lift, so the
    /// claim would pass for the wrong reason.
    @Test func aTouchLandingAgainPastTheDropoutIntervalIsANewContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 40, y: 50)), down(2)], at: 0)
        _ = recogniser.read([down(2)], at: 0.030)

        let past = Instant(0.030 + Glass.dropoutInterval + 0.010)
        _ = recogniser.read([down(1, at: Position(x: 49, y: 50)), down(2)], at: past)

        let returned = recogniser.glass.first { $0.touch == Touch(value: 1) }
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
        _ = recogniser.read([down(2)], at: Instant(0.050) + Glass.dropoutInterval)

        #expect(recogniser.glass.map(\.touch) == [Touch(value: 2)])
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

        #expect(recogniser.glass.map(\.touch) == [Touch(value: 1), Touch(value: 2)])
    }

    @Test func aTouchLeftOutAndReportedAgainInsideTheDropoutIntervalIsOneContact() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: Position(x: 45, y: 50)), down(2)], at: 0)
        _ = recogniser.read([down(2)], at: 0.030)
        // Left out and still on the glass: dropped, not gone, so the report below reopens it.
        #expect(recogniser.glass.map(\.touch) == [Touch(value: 1), Touch(value: 2)])

        _ = recogniser.read([down(1, at: Position(x: 45, y: 50)), down(2)], at: 0.050)

        // Asked of touch 1 by name: its companion has the same landing and origin, so any would
        // pass.
        let healed = recogniser.glass.first { $0.touch == Touch(value: 1) }
        #expect(recogniser.glass.count == 2)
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
        #expect(recogniser.glass.map(\.touch)
            == [Touch(value: 1), Touch(value: 2), Touch(value: 3)])

        settled += recogniser.read(fingersLift + [down(1, at: thumb)], at: 0.440)
        let reopened = recogniser.glass.first { $0.touch == Touch(value: 1) }
        #expect(reopened?.landed == 0)
        #expect(reopened?.expires == 0.250)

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

        let landed = recogniser.glass.first { $0.touch == Touch(value: 2) }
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

        #expect(recogniser.glass.map(\.landed) == [0.500])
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

        let landed = recogniser.glass.first { $0.touch == Touch(value: 1) }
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
        #expect(recogniser.glass.first { $0.touch == Touch(value: 1) }?.landed == 0)
    }

    /// The stream hands a number out again once it is done with a touch.
    @Test func aTouchReportedFarFromItsHiddenContactIsAnotherFinger() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (thumb, finger) = (Position(x: 20, y: 10), Position(x: 80, y: 80))

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: finger), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([down(2, at: finger), down(1, at: Position(x: 40, y: 20))], at: 0.500)

        let landed = recogniser.glass.first { $0.touch == Touch(value: 1) }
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
        #expect(recogniser.nextRead == Instant(0.545) + Glass.dropoutInterval)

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
        #expect(recogniser.glass.map(\.landed) == [0])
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
        #expect(recogniser.nextRead == Instant(0.545) + Glass.dropoutInterval)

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

    /// A lone contact carries an expiry, since one finger can be a tap; `nil` means it can never be
    /// one.
    @Test func aContactOnItsOwnCarriesAnExpiry() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1)], at: 0)

        #expect(recogniser.glass.map(\.expires) == [0.250])
    }

    /// Every member of a group expires together: the cap runs from the group's first landing.
    @Test func everyContactOfAGroupExpiresAtItsFirstLandingPlusTheDurationCap() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1), at: 0)
        _ = recogniser.read(stream.lands(2), at: 0.006)

        #expect(recogniser.glass.map(\.expires) == [0.250, 0.250])
    }

    /// A companion keeps its expiry when a member leaves: losing one does not restart the clock.
    @Test func aCompanionKeepsItsExpiryWhenTheContactBesideItLeaves() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lifts(1), at: 0.05)
        _ = recogniser.read(stream.lands(2), at: Instant(0.05) + Glass.dropoutInterval)

        #expect(recogniser.glass.map(\.touch) == [Touch(value: 2)])
        #expect(recogniser.glass.map(\.expires) == [0.250])
    }

    /// A hidden contact is on the glass: the engine holds it open for its touch to come back, so
    /// leaving it out would report a departure it has not concluded.
    @Test func aHiddenContactIsStillOnTheGlass() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let thumb = Position(x: 20, y: 10)

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: Position(x: 80, y: 80)), up(1, at: thumb)], at: 0.320)

        let hidden = recogniser.glass.first { $0.touch == Touch(value: 1) }
        #expect(hidden?.landed == 0)
        #expect(hidden?.expires == 0.250)
    }

    /// Touch 2 stays down: a lone contact is kept only while something is down, else it would
    /// settle at its own lift.
    @Test func aDroppedContactIsOnTheGlassUntilTheDropoutIntervalHasPassed() {
        var recogniser = Recogniser(thresholds: Thresholds())

        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2), at: 0)
        _ = recogniser.read(stream.lifts(1), at: 0.050)
        #expect(recogniser.glass.map(\.touch) == [Touch(value: 1), Touch(value: 2)])

        _ = recogniser.read(stream.lands(2), at: Instant(0.050) + Glass.dropoutInterval)
        #expect(recogniser.glass.map(\.touch) == [Touch(value: 2)])
    }

    @Test func everyContactInsideASettledTapHasNoExpiry() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 0)

        let tapped = recogniser.read([up(1), up(2)], at: 0.070).taps
        #expect(tapped.count == 1)
        #expect(tapped.allSatisfy { $0.contacts.allSatisfy { $0.expires == nil } })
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
        #expect(recogniser.nextRead == Instant(0.079) + Glass.dropoutInterval)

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

    /// A finger landing outside the guard and sliding in is a member throughout: read as a lift, a
    /// short drag towards the edge would settle as a tap.
    @Test func aContactThatLandsOutsideTheGuardAndSlidesInIsRefusedOnTravel() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1) + stream.lands(2, at: Position(x: 120, y: 20)), at: 0)
        let settled = recogniser.read(stream.lifts(1) + stream.lifts(2, at: Self.brush), at: 0.060)

        #expect(settled.taps.isEmpty)
        #expect(settled.refused.map(\.travel) == [Millimetres(18)])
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

    /// A guarded contact never had a window to run out, so it has no expiry and draws unlit.
    @Test func aGuardedContactOnTheGlassHasNoExpiry() {
        var recogniser = Recogniser(thresholds: Self.guarded)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1) + stream.lands(9, at: Self.brush), at: 0)

        #expect(recogniser.glass.map(\.expires) == [0.250, nil])
    }

    @Test func withTheGuardOffABrushIsAFingerAndLights() {
        var off = Thresholds()
        off.isPalmGuardOn = false
        var recogniser = Recogniser(thresholds: off)
        var stream = Reporting()

        _ = recogniser.read(stream.lands(1, 2, 3, 4) + stream.lands(9, at: Self.brush), at: 0)
        #expect(recogniser.glass.map(\.expires) == [0.250, 0.250, 0.250, 0.250, 0.250])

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

        _ = recogniser.read(stream.lands(1, 2, at: Position(x: 40, y: 50)), at: 0)
        let swiped = recogniser.read(stream.lifts(1, 2, at: Position(x: 60, y: 50)), at: 0.070)
        #expect(swiped.refused.map(\.travel) == [Millimetres(20)])
        #expect(swiped.fired.isEmpty)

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

    // MARK: - Time, and thresholds

    /// A machine that sleeps in the timer's window fires it late with an instant already behind
    /// handled reports. Without clamping, a lift is stamped before its own landing and a tap comes
    /// out with a negative duration.
    @Test func timeNeverRunsBackwards() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1), down(2)], at: 1.0)

        #expect(recogniser.read([up(1), up(2)], at: 0.5).taps.map(\.duration) == [0])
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
