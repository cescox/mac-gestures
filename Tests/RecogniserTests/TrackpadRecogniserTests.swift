import Foundation
import Testing
import Frames
import Scoring

@testable import Recogniser

/// Hand-authored frames, one case per rule, against one trackpad's recogniser. `ScoreTests` makes
/// the product claim against recordings of real hands.
@Suite struct TrackpadRecogniserTests {
    @Test func contactsLandingAndLiftingTogetherAreATap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)]))

        #expect(lifted.acceptances.map(\.fingers) == [3])
        #expect(lifted.refusals.isEmpty)
    }

    // MARK: - Who is in the tap

    @Test func aContactLandingInsideTheLandWindowJoinsTheTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2)]))
        _ = recogniser.ingest(frame(at: 0.080, [down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.12, [up(1), up(2), up(3)]))

        #expect(lifted.acceptances.map(\.fingers) == [3])
    }

    /// A late contact costs a miscount, not a refusal.
    @Test func aContactLandingAfterTheLandWindowIsLeftOut() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2)]))
        _ = recogniser.ingest(frame(at: 0.081, [down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.12, [up(1), up(2), up(3)]))

        #expect(lifted.acceptances.map(\.fingers) == [2])
    }

    /// Left out because it did not land with the others, not because anything decided it is a palm.
    @Test func aContactAlreadyOnTheGlassIsNoPartOfTheTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1)]))
        _ = recogniser.wake(at: 0.5)

        _ = recogniser.ingest(frame(at: 1.0, [down(2), down(3), down(4)]))
        let lifted = recogniser.ingest(frame(at: 1.07, [up(2), up(3), up(4)]))

        #expect(lifted.acceptances.map(\.fingers) == [3])
    }

    /// Keyed on number, never position: by position the second tap would read as a journey.
    @Test func aContactThatLiftsAndLandsAgainReadsAsNew() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1, x: 0.1)]))
        _ = recogniser.ingest(frame(at: 0.07, [up(1, x: 0.1)]))

        _ = recogniser.ingest(frame(at: 1.0, [down(2, x: 0.9), down(3, x: 0.9)]))
        let lifted = recogniser.ingest(frame(at: 1.07, [up(2, x: 0.9), up(3, x: 0.9)]))

        #expect(lifted.acceptances.map(\.maxTravel) == [0])
    }

    // MARK: - The four ways a cohort is refused

    @Test func aTapStayingInsideTheTravelCapIsStillATap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [down(1, x: afterTravelling(7.9)), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)]))

        #expect(lifted.acceptances.count == 1)
    }

    @Test func aTapStrayingPastTheTravelCapIsASwipe() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [down(1, x: afterTravelling(8.1)), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)]))

        #expect(lifted.refusals.map(\.reason) == [.travelled])
    }

    @Test func aTapEndingInsideTheTapWindowIsStillATap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.399, [up(1), up(2), up(3)]))

        #expect(lifted.acceptances.count == 1)
    }

    @Test func aTapOutlastingTheTapWindowIsAHold() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.401, [up(1), up(2), up(3)]))

        #expect(lifted.refusals.map(\.reason) == [.neverLifted])
    }

    @Test func contactsLeavingInsideTheLiftWindowStillLiftedTogether() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [up(1)]))
        let lifted = recogniser.ingest(frame(at: 0.129, [up(2), up(3)]))

        #expect(lifted.acceptances.count == 1)
    }

    @Test func contactsLeavingBeyondTheLiftWindowDidNotLiftTogether() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [up(1)]))
        let lifted = recogniser.ingest(frame(at: 0.131, [up(2), up(3)]))

        #expect(lifted.refusals.map(\.reason) == [.staggeredLift])
    }

    /// Inclusive edge: the wake is set for the instant the window closes, so a strict edge would
    /// leave a wake that does nothing and reschedules nothing.
    @Test func contactsStillDownWhenTheTapWindowClosesAreAHandSettling() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))

        #expect(recogniser.wake(at: 0.399).refusals.isEmpty)
        #expect(recogniser.nextWake == Thresholds().tapWindow)
        #expect(recogniser.wake(at: 0.400).refusals.map(\.reason) == [.neverLifted])
        #expect(recogniser.nextWake == nil)
    }

    @Test func aSingleContactSettlingIsNotReportedAtAll() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        _ = recogniser.ingest(frame(at: 0, [down(1)]))

        #expect(recogniser.wake(at: 0.5).isEmpty)
    }

    // MARK: - Counting taps into a gesture

    /// Nothing fires without a wake: a trackpad nobody is touching sends nothing.
    @Test func aTapAloneIsNotYetAGesture() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0, on: &recogniser)

        #expect(tapped.acceptances.count == 1)
        #expect(tapped.gestures.isEmpty)
        #expect(recogniser.wake(at: 0.1).gestures.isEmpty)
        #expect(recogniser.wake(at: 0.5).gestures == [Gesture(fingers: 3, taps: 1)])
    }

    @Test func twoTapsInsideTheIntervalAreOneDoubleTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        tapping.tap(3, at: 0.2, on: &recogniser)

        #expect(recogniser.wake(at: 0.4).gestures.isEmpty)
        #expect(recogniser.wake(at: 0.6).gestures == [Gesture(fingers: 3, taps: 2)])
    }

    /// Frames are written, not recorded, so this is identical on every run; it cannot say whether
    /// real hands do this.
    @Test func aTripleTapFiresAtEveryOfferedFingerCount() {
        for fingers in 3...5 {
            var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
            var tapping = Tapping()

            tapping.tap(fingers, at: 0, on: &recogniser)
            tapping.tap(fingers, at: 0.201, on: &recogniser)
            tapping.tap(fingers, at: 0.402, on: &recogniser)

            #expect(recogniser.wake(at: 0.8).gestures == [Gesture(fingers: fingers, taps: 3)])
        }
    }

    /// The margin as a test: shortening the interval past the slowest recorded triple fails this.
    @Test func theSlowestRecordedTripleTapIsStillOneGesture() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        tapping.tap(3, at: 0.233, on: &recogniser)
        tapping.tap(3, at: 0.466, on: &recogniser)

        #expect(recogniser.wake(at: 0.9).gestures == [Gesture(fingers: 3, taps: 3)])
    }

    @Test func twoTapsEitherSideOfTheIntervalAreTwoSingleTaps() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        _ = recogniser.wake(at: 0.4)
        tapping.tap(3, at: 0.5, on: &recogniser)

        #expect(recogniser.wake(at: 1.0).gestures == [Gesture(fingers: 3, taps: 1)])
    }

    /// Whether a wake intervened must not matter, or the interval would be itself plus the next
    /// wake.
    @Test func aTapAfterTheIntervalOpensANewGestureWhetherOrNotAWakeIntervened() {
        // Read from the threshold, so re-sweeping the interval carries this case with it.
        let fallsDueAt = 0.070 + Thresholds().multiTapInterval

        func gestures(wakingAt wake: TimeInterval?) -> [Gesture] {
            var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
            var tapping = Tapping()
            tapping.tap(3, at: 0, on: &recogniser)

            // The second tap straddles that moment: the only place a wake can change the answer.
            let second = tapping.tap(3, at: fallsDueAt - 0.010)
            var counted = recogniser.ingest(second.landing).gestures
            counted += wake.map { recogniser.wake(at: $0).gestures } ?? []
            counted += recogniser.ingest(second.lifting).gestures

            return counted + recogniser.wake(at: fallsDueAt + 1.0).gestures
        }

        #expect(gestures(wakingAt: nil) == [Gesture(fingers: 3, taps: 1), Gesture(fingers: 3, taps: 1)])
        #expect(gestures(wakingAt: fallsDueAt + 0.005) == gestures(wakingAt: nil))
    }

    /// Both come back from one `ingest` and carry no time, so their order is the only record of
    /// which came first.
    @Test func aGestureThatFellDueEarlierIsReportedBeforeThisFramesTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()
        let fallsDueAt = 0.070 + Thresholds().multiTapInterval

        tapping.tap(3, at: 0, on: &recogniser)

        // Lands before that moment and is accepted after it, with no wake between.
        let second = tapping.tap(3, at: fallsDueAt - 0.010)
        _ = recogniser.ingest(second.landing)

        #expect(recogniser.ingest(second.lifting).kinds == [.gesture, .tap])
    }

    @Test func aGestureOfMoreTapsThanAnythingOfferedIsStillEmitted() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        for tap in 0..<5 { tapping.tap(3, at: Double(tap) * 0.2, on: &recogniser) }

        #expect(recogniser.wake(at: 1.5).gestures == [Gesture(fingers: 3, taps: 5)])
    }

    @Test func aTapOfADifferentFingerCountEmitsTheGestureItInterrupted() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        let four = tapping.tap(4, at: 0.2, on: &recogniser)

        #expect(four.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(recogniser.wake(at: 0.8).gestures == [Gesture(fingers: 4, taps: 1)])
    }

    // MARK: - Naming the next wake

    @Test func aRecogniserWithNothingPendingNamesNoWake() {
        let recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        #expect(recogniser.nextWake == nil)
    }

    @Test func aPendingGestureNamesItsDeadlineAsTheNextWake() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)

        #expect(recogniser.nextWake == 0.070 + Thresholds().multiTapInterval)
        #expect(recogniser.wake(at: 0.5).gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(recogniser.nextWake == nil)
        #expect(recogniser.wake(at: 0.5).isEmpty)   // waking twice is harmless
    }

    /// A resting hand delivers no frames, so only this wake can say when it stopped being a
    /// candidate.
    @Test func anOpenCohortNamesTheTapWindowAsTheNextWake() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0.5, [down(1), down(2)]))

        #expect(recogniser.nextWake == 0.5 + Thresholds().tapWindow)
    }

    @Test func theNextWakeIsTheEarlierOfTheTwoDeadlines() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()
        let gestureDue = 0.070 + Thresholds().multiTapInterval

        tapping.tap(3, at: 0, on: &recogniser)
        _ = recogniser.ingest(frame(at: 0.2, [down(4), down(5)]))

        #expect(recogniser.nextWake == gestureDue)
        #expect(recogniser.wake(at: gestureDue).gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(recogniser.nextWake == 0.2 + Thresholds().tapWindow)
    }

    // MARK: - The clock

    /// The times are hours apart to show that a recogniser holds no absolute time of its own.
    @Test func aRecogniserHoldsNoAbsoluteTimeOfItsOwn() {
        var built = TrackpadRecogniser(trackpad: builtInTrackpad)
        var external = TrackpadRecogniser(trackpad: Size(millimetresWide: 156, high: 110))

        _ = built.ingest(frame(at: 10, on: 1, [down(1), down(2), down(3)]))
        _ = external.ingest(frame(at: 90_000, on: 2, [down(4), down(5)]))
        let onBuilt = built.ingest(frame(at: 10.07, on: 1, [up(1), up(2), up(3)]))
        let onExternal = external.ingest(frame(at: 90_000.07, on: 2, [up(4), up(5)]))

        #expect(onBuilt.acceptances.map(\.fingers) == [3])
        #expect(onExternal.acceptances.map(\.fingers) == [2])
    }
}
