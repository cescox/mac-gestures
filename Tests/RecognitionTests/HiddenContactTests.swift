import Testing

import Recognition

/// A resting touch the trackpad stops reporting while younger fingers are down beside it, kept
/// while they stay and reopened as itself when it comes back near where it was.
@Suite struct HiddenContactTests {
    /// Two rounds, because the phantom fires when the reopened contact is hidden again: a fresh
    /// contact with no travel is a tap by every rule.
    @Test func aRestingTouchTheTrackpadStopsReportingComesBackAsItself() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))
        let fingersLand = [down(2, at: index), down(3, at: middle)]
        let fingersLift = [up(2, at: index), up(3, at: middle)]
        var settled: [GestureEvent] = []

        settled += recogniser.read([down(1, at: thumb)], at: 0)
        let resting = recogniser.strokes.contacts.map(\.id)
        settled += recogniser.read(fingersLand + [up(1, at: thumb)], at: 0.320)
        // The finger never left: the engine holds it open for its touch to come back.
        #expect(recogniser.strokes.contacts.count == 3)
        #expect(recogniser.strokes.contacts.with(resting.first) != nil)

        settled += recogniser.read(fingersLift + [down(1, at: thumb)], at: 0.440)
        let reopened = recogniser.strokes.first { $0.contacts.map(\.id) == resting }
        #expect(reopened?.landed == 0)
        #expect(reopened?.tapWindowCloses == 0.250)

        settled += recogniser.read(fingersLand + [up(1, at: thumb)], at: 0.600)
        settled += recogniser.read(fingersLift + [down(1, at: thumb)], at: 0.700)
        settled += recogniser.everythingStillOwed()

        #expect(settled.tapped.map(\.fingers) == [2, 2])
        #expect(settled.fired == [Gesture.tap(fingers: 2, count: 2)])
    }

    @Test func aRestingTouchEndedAsFingersLandIsStillOnTheGlass() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let fingers = [down(2, at: Position(x: 80, y: 80)), down(3, at: Position(x: 100, y: 80))]

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        let resting = try #require(recogniser.strokes.contacts.first?.id)
        _ = recogniser.read([up(1, at: thumb)] + fingers, at: 0.900)
        _ = recogniser.read(fingers, at: 1.500)

        let thumbContact = try #require(recogniser.strokes.contacts.with(resting))
        #expect(thumbContact.lifted == nil)
    }

    @Test func aRestingTouchEndedWhileFingersStayLeavesTheGlassButComesBackAsItself() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let fingers = [down(2, at: Position(x: 80, y: 80)), down(3, at: Position(x: 100, y: 80))]

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        let resting = try #require(recogniser.strokes.contacts.first?.id)
        _ = recogniser.read([down(1, at: thumb)] + fingers, at: 0.900)
        _ = recogniser.read(fingers, at: 1.600)
        _ = recogniser.read(fingers, at: 1.700)
        #expect(recogniser.strokes.contacts.with(resting) == nil)

        _ = recogniser.read([down(1, at: thumb)] + fingers, at: 2.000)
        #expect(recogniser.strokes.contacts.with(resting) != nil)
    }

    /// A silence says nothing, so the finger stays on the glass.
    @Test func aHiddenFingerIsStillThereThroughTheQuietAfterTheFingersThatHidItLift() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let finger = Position(x: 80, y: 80)

        _ = recogniser.read([down(1, at: finger)], at: 0)
        let resting = try #require(recogniser.strokes.contacts.first?.id)
        _ = recogniser.read([down(1, at: finger)], at: 1)
        _ = recogniser.read([down(2, at: thumb), up(1, at: finger)], at: 2.000)
        _ = recogniser.read([up(2, at: thumb)], at: 2.033)
        _ = recogniser.advance(to: 2.400)
        #expect(recogniser.strokes.contacts.with(resting) != nil)

        _ = recogniser.read([down(2, at: thumb)], at: 2.500)
        #expect(recogniser.strokes.contacts.with(resting) != nil)
        _ = recogniser.read([up(2, at: thumb), down(1, at: finger)], at: 3.100)
        #expect(recogniser.strokes.contacts.with(resting)?.landed == 0)
    }

    /// Two reports can carry one instant and only a later one can say the finger has gone.
    @Test func aSecondReportInTheInstantThatUncoveredAHiddenFingerDoesNotLetItGo() throws {
        var recogniser = Recogniser(thresholds: Thresholds())
        let finger = Position(x: 80, y: 80)

        _ = recogniser.read([down(1, at: finger)], at: 0)
        let resting = try #require(recogniser.strokes.contacts.first?.id)
        _ = recogniser.read([down(1, at: finger)], at: 1)
        _ = recogniser.read([down(2, at: thumb), up(1, at: finger)], at: 2.000)
        _ = recogniser.read([up(2, at: thumb)], at: 2.033)
        _ = recogniser.read([up(2, at: thumb)], at: 2.033)
        _ = recogniser.advance(to: 2.400)

        #expect(recogniser.strokes.contacts.with(resting) != nil)
    }

    @Test func aHiddenFingerIsLetGoByAReportOrALongQuiet() throws {
        let finger = Position(x: 80, y: 80)
        let palm = Position(x: 120, y: 10)
        for byAReport in [true, false] {
            var recogniser = Recogniser(thresholds: Thresholds())
            _ = recogniser.read([down(3, at: palm)], at: 0)
            _ = recogniser.read([down(3, at: palm), down(1, at: finger)], at: 0.100)
            let resting = try #require(recogniser.strokes.contacts.last?.id)
            _ = recogniser.read([down(3, at: palm), down(2, at: thumb), up(1, at: finger)], at: 2.000)
            _ = recogniser.read([down(3, at: palm), up(2, at: thumb)], at: 2.033)
            if byAReport {
                _ = recogniser.read([down(3, at: palm)], at: 2.100)
            } else {
                _ = recogniser.advance(to: 3.200)
            }
            #expect(recogniser.strokes.contacts.with(resting) == nil)
        }
    }

    /// Younger, never merely down: a resting thumb is older than every tap beside it, and a contact
    /// it could hold would never tap again while it rests.
    @Test func aContactThatLeavesWithNothingYoungerDownIsNotHidden() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let finger = Position(x: 80, y: 80)

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(1, at: thumb), down(2, at: finger)], at: 0.100)
        _ = recogniser.read([down(1, at: thumb), up(2, at: finger)], at: 0.400)
        _ = recogniser.read([down(1, at: thumb), down(2, at: finger + nudge)], at: 0.520)

        #expect(recogniser.strokes.contacts.map(\.landed) == [0, 0.520])
    }

    /// The fingers lifting does not restart the clock: a rolling tap's first finger is hidden like
    /// a thumb, and its next landing has to read as its own.
    @Test func aHiddenContactIsReleasedADropoutIntervalAfterItsOwnLift() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        _ = recogniser.read([down(2, at: index), down(3, at: middle), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([up(2, at: index), up(3, at: middle)], at: 0.440)
        _ = recogniser.read([down(1, at: thumb)], at: 0.500)

        #expect(recogniser.strokes.contacts.map(\.landed) == [0.500])
    }

    @Test func aYoungContactTheTrackpadEndsWhenFingersLandIsJudgedLikeAnyOther() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let index = Position(x: 80, y: 80)
        var settled: [GestureEvent] = []

        settled += recogniser.read([down(1, at: thumb)], at: 0)
        settled += recogniser.read([down(2, at: index), up(1, at: thumb)], at: 0.100)
        settled += recogniser.read([down(2, at: index)], at: 0.300)

        #expect(settled.tapped.map(\.fingers) == [1])
    }

    @Test func aContactOnAnotherTrackpadHidesNothing() {
        var recogniser = Recogniser(thresholds: Thresholds())

        _ = recogniser.read([down(1, at: thumb, on: 1)], at: 0)
        _ = recogniser.read([down(2, on: 2)], at: 0.320)
        _ = recogniser.read([up(1, at: thumb, on: 1)], at: 0.320)
        _ = recogniser.read([down(2, on: 2)], at: 0.440)
        _ = recogniser.read([down(1, at: thumb + nudge, on: 1)], at: 0.440)

        #expect(recogniser.strokes.contacts.map(\.landed) == [0.320, 0.440])
    }

    @Test func aHiddenContactStaysHiddenForAsLongAsTheFingersStayDown() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let finger = Position(x: 80, y: 80)

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        let resting = recogniser.strokes.contacts.first?.id
        _ = recogniser.read([down(2, at: finger), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([down(2, at: finger)], at: 1.500)
        _ = recogniser.read([up(2, at: finger), down(1, at: thumb)], at: 2.000)

        // Asked of the thumb by its id: the finger that lifted in this report is on the glass too.
        #expect(recogniser.strokes.contacts.with(resting)?.landed == 0)
    }

    /// The stream hands a number out again once it is done with a touch.
    @Test func aTouchReportedFarFromItsHiddenContactIsAnotherFinger() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let finger = Position(x: 80, y: 80)

        _ = recogniser.read([down(1, at: thumb)], at: 0)
        let resting = recogniser.strokes.contacts.first?.id
        _ = recogniser.read([down(2, at: finger), up(1, at: thumb)], at: 0.320)
        _ = recogniser.read([down(2, at: finger), down(1, at: Position(x: 40, y: 20))], at: 0.500)

        #expect(recogniser.strokes.contacts.with(resting) == nil)
        #expect(recogniser.strokes.contacts.map(\.landed).contains(0.500))
    }

    /// Waiting would hold every action back while the hand stays on the glass.
    @Test func aHiddenContactDoesNotHoldBackTheCount() {
        var recogniser = Recogniser(thresholds: Thresholds())
        let (index, middle) = (Position(x: 80, y: 80), Position(x: 100, y: 80))
        var settled: [GestureEvent] = []

        settled += recogniser.read([down(1, at: thumb)], at: 0)
        settled += recogniser.read([down(2, at: index), down(3, at: middle), up(1, at: thumb)], at: 0.320)
        settled += recogniser.read([up(2, at: index), up(3, at: middle), down(1, at: thumb)], at: 0.390)
        settled += recogniser.read([down(4, at: index), down(5, at: middle), up(1, at: thumb)], at: 0.500)
        #expect(settled.tapped.map(\.fingers) == [2])

        let fires = Instant(0.390) + Thresholds.shippedMultiTapInterval
        #expect(recogniser.deadline == fires)
        #expect(recogniser.advance(to: fires).fired == [Gesture.tap(fingers: 2, count: 1)])
    }

    /// The thumb returns too far to be the same touch, which has the shape of a hide; but the
    /// fingers swiped together, so they left, and the next swipe beside them is a new stroke of
    /// three.
    @Test func aThumbReturningAsASwipeLiftsDoesNotHideItsFingers() {
        var recogniser = Recogniser(thresholds: Thresholds())
        var stream = Reporting()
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
        stream.lands(1, 2, 3, at: past + nudge)
        stream.lifts(9)
        _ = recogniser.read(stream.report(), at: 2)
        stream.moves(1, 2, 3, to: further)
        let again = recogniser.read(stream.report(), at: 2.3)

        #expect(again.fired == [Gesture.swipe(fingers: 3, .left)])
    }

    /// A resting thumb's report drifts on every return, now and then past the drift. Left
    /// unhideable, each later return would land as a new contact and, in a wide tap window, be a
    /// stray.
    @Test func aThumbThatDriftedIntoASwipeOfOneIsStillHidden() {
        var wide = Thresholds()
        wide.tapWindow = 0.5
        var recogniser = Recogniser(thresholds: wide)
        var stream = Reporting()
        let past = middleOfTheGlass + Displacement(dx: -10, dy: 0)
        var concluded: [GestureEvent] = []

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
        concluded += recogniser.read(stream.report(), at: 2.3)
        stream.moves(9, to: thumb + Displacement(dx: 0, dy: 7))
        concluded += recogniser.read(stream.report(), at: 2.5)
        stream.lands(1, 2, 3)
        stream.lifts(9)
        concluded += recogniser.read(stream.report(), at: 2.6)
        stream.lifts(1, 2, 3, at: past)
        concluded += recogniser.read(stream.report(), at: 2.9)
        concluded += recogniser.everythingStillOwed()

        #expect(concluded.strayed.isEmpty)
        #expect(concluded.fired.swipes == [Gesture.swipe(fingers: 3, .left)])
    }
}
