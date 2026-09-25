import Testing

import Recognition

/// A resting touch the trackpad stops reporting while younger fingers are down beside it, kept
/// while they stay and reopened as itself when it comes back near where it was.
@Suite struct HiddenContactTests {
    /// Two rounds, because the phantom fires when the reopened contact is hidden again: a fresh
    /// contact with no travel is a tap by every rule.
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
        _ = recogniser.read([down(2, on: 2)], at: 0.320)
        _ = recogniser.read([up(1, at: thumb, on: 1)], at: 0.320)
        _ = recogniser.read([down(2, on: 2)], at: 0.440)
        _ = recogniser.read([down(1, at: thumb, on: 1)], at: 0.440)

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

    /// A hand that swiped is never hidden: a thumb returning as the fingers lift looks like a
    /// hidden touch coming back, but the fingers moved together, so they left and the next swipe is
    /// new.
    @Test func aThumbReturningAsASwipeLiftsDoesNotHideItsFingers() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
        let thumb = Position(x: 30, y: 15)
        let thumbAgain = thumb + Displacement(dx: 0, dy: 12)
        let past = middleOfTheGlass + Displacement(dx: -10, dy: 0)
        let further = past + Displacement(dx: -10, dy: 0)

        stream.lands(9, at: thumb)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(1, 2, 3)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 1)
        stream.moves(1, 2, 3, to: past)
        _ = recogniser.read(stream.report(), at: 1.3)
        stream.lifts(1, 2, 3)
        stream.lands(9, at: thumbAgain)
        _ = recogniser.read(stream.report(), at: 1.4)
        stream.lands(1, 2, 3, at: past)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 2)
        stream.moves(1, 2, 3, to: further)
        let again = recogniser.read(stream.report(), at: 2.3)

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
        let past = middleOfTheGlass + Displacement(dx: -10, dy: 0)
        var outcomes: [Outcome] = []

        stream.lands(9, at: thumb)
        _ = recogniser.read(stream.report(), at: 0)
        stream.lands(1, 2, 3)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 1)
        stream.moves(1, 2, 3, to: past)
        _ = recogniser.read(stream.report(), at: 1.2)
        stream.lifts(1, 2, 3)
        stream.lands(9, at: thumb)
        _ = recogniser.read(stream.report(), at: 1.3)
        stream.moves(9, to: thumb + Displacement(dx: 0, dy: 7))
        let drifted = recogniser.read(stream.report(), at: 1.5)
        #expect(drifted.fired == [Gesture.swipe(fingers: 1, .up)])

        stream.lands(1, 2, 3)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 2)
        stream.moves(1, 2, 3, to: past)
        _ = recogniser.read(stream.report(), at: 2.2)
        stream.lifts(1, 2, 3)
        stream.lands(9, at: thumb + Displacement(dx: 0, dy: 3))
        outcomes += recogniser.read(stream.report(), at: 2.3)
        stream.moves(9, to: thumb + Displacement(dx: 0, dy: 7))
        outcomes += recogniser.read(stream.report(), at: 2.5)
        stream.lands(1, 2, 3)
        stream.lifts(9)
        outcomes += recogniser.read(stream.report(), at: 2.6)
        stream.lifts(1, 2, 3, at: past)
        outcomes += recogniser.read(stream.report(), at: 2.9)
        outcomes += recogniser.everythingStillOwed()

        #expect(outcomes.refused.isEmpty)
        #expect(outcomes.fired.swipes == [Gesture.swipe(fingers: 3, .left)])
    }
}
