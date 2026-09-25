import Testing

import Recognition

/// The pending gesture: a tap joins the gesture being counted or displaces it, and a stroke that
/// could still be the joining tap holds the count back until it settles.
@Suite struct PendingGestureTests {
    /// The wait counts from the lift, not the settle: measured at its own settle the second tap
    /// would arrive a together interval late and start a second count, running the single-tap
    /// action twice.
    ///
    /// A third finger stays down with the pair, which holds their settle past the lift; otherwise
    /// the two instants coincide and any trace would pass.
    @Test func theMultiTapIntervalIsCountedFromTheLiftAndNotFromTheSettle() {
        let thresholds = Thresholds()
        var recogniser = Recogniser(thresholds: thresholds)
        var stream = Reporting()
        let held: Double = 0.070

        let firstLift = Instant(thresholds.togetherInterval + 0.090)
        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: firstLift - held)
        stream.lifts(1, 2)
        _ = recogniser.read(stream.report(), at: firstLift)

        // Just inside the deadline: a read settles what fell due before taking what arrived.
        let joining = firstLift + thresholds.multiTapInterval - 0.005
        stream.lands(3, 4, 5)
        _ = recogniser.read(stream.report(), at: joining - held)
        stream.lifts(3, 4)
        _ = recogniser.read(stream.report(), at: joining)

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
    /// A finger rests throughout, which is what leaves a stroke settling at all.
    @Test func theCountWaitsForAStrokeThatCouldStillJoinIt() {
        let thresholds = Thresholds()
        var recogniser = Recogniser(thresholds: thresholds)
        var stream = Reporting()
        let held: Double = 0.070

        stream.lands(9)
        _ = recogniser.read(stream.report(), at: 0)

        let firstLift = Instant(thresholds.togetherInterval + 0.090)
        stream.lands(1, 2)
        _ = recogniser.read(stream.report(), at: firstLift - held)
        stream.lifts(1, 2)
        _ = recogniser.read(stream.report(), at: firstLift)

        // Lifting just inside the deadline, so the stroke is still settling when the count falls
        // due.
        let deadline = firstLift + thresholds.multiTapInterval
        stream.lands(3, 4)
        _ = recogniser.read(stream.report(), at: deadline - 0.005 - held)
        stream.lifts(3, 4)
        _ = recogniser.read(stream.report(), at: deadline - 0.005)

        #expect(recogniser.read([], at: deadline).fired.isEmpty)
        #expect(recogniser.everythingStillOwed().fired == [Gesture.taps(fingers: 2, count: 2)])
    }
}
