import Foundation
import Testing
import Authoring
import Frames
import Scoring

@testable import Recogniser

/// Hand-authored frames, one case per rule, against one trackpad's recogniser. `ScoreTests` makes
/// the product claim against recordings of real hands.
@Suite struct TrackpadRecogniserTests {
    @Test func contactsLandingAndLiftingTogetherAreATap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.acceptances.map(\.fingers) == [3])
        #expect(lifted.refusals.isEmpty)
    }

    // MARK: - The instant a recognition settled

    @Test func anAcceptedTapCarriesTheTimeOfTheFrameThatCompletedIt() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 10, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 10.07, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.map(\.time) == [10.07])
    }

    /// A gesture settles on no frame, so it carries the instant its wake was taken at: a late wake
    /// dates it late.
    @Test func aGestureCarriesTheDeadlineItWasWokenFor() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()
        let due = 0.070 + Thresholds().multiTapInterval

        tapping.tap(3, at: 0, on: &recogniser)

        #expect(recogniser.wake(at: due).recognitions.map(\.time) == [due])
    }

    // MARK: - Who is in the tap

    @Test func aContactLandingInsideTheLandWindowJoinsTheTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2)]))
        _ = recogniser.ingest(frame(at: 0.080, [down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.12, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.acceptances.map(\.fingers) == [3])
    }

    /// A late contact costs a miscount, not a refusal.
    @Test func aContactLandingAfterTheLandWindowIsLeftOut() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2)]))
        _ = recogniser.ingest(frame(at: 0.081, [down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.12, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.acceptances.map(\.fingers) == [2])
    }

    /// Left out because it did not land with the others, not because anything decided it is a palm.
    @Test func aContactAlreadyOnTheGlassIsNoPartOfTheTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1)]))
        _ = recogniser.wake(at: 0.5)

        _ = recogniser.ingest(frame(at: 1.0, [down(2), down(3), down(4)]))
        let lifted = recogniser.ingest(frame(at: 1.07, [up(2), up(3), up(4)])).recognitions

        #expect(lifted.acceptances.map(\.fingers) == [3])
    }

    @Test func anAcceptedTapNamesItsOwnMembers() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)])).recognitions

        guard case let .tapAccepted(_, members) = lifted.first?.outcome else {
            Issue.record("expected a tapAccepted recognition, got \(lifted)")
            return
        }
        #expect(members == [1, 2, 3].map { ContactNumber(value: $0) })
    }

    @Test func aLateContactIsNotAMember() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2)]))
        _ = recogniser.ingest(frame(at: 0.081, [down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.12, [up(1), up(2), up(3)])).recognitions

        guard case let .tapAccepted(_, members) = lifted.first?.outcome else {
            Issue.record("expected a tapAccepted recognition, got \(lifted)")
            return
        }
        #expect(members == [1, 2].map { ContactNumber(value: $0) })
    }

    /// Keyed on number, never position: by position the second tap would read as a journey.
    @Test func aContactThatLiftsAndLandsAgainReadsAsNew() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1, x: 0.1)]))
        _ = recogniser.ingest(frame(at: 0.07, [up(1, x: 0.1)]))

        _ = recogniser.ingest(frame(at: 1.0, [down(2, x: 0.9), down(3, x: 0.9)]))
        let lifted = recogniser.ingest(frame(at: 1.07, [up(2, x: 0.9), up(3, x: 0.9)])).recognitions

        #expect(lifted.acceptances.map(\.maxTravel) == [0])
    }

    // MARK: - Who is still a candidate

    /// Candidacy is answered with the deadline, never read, so no caller can hold a stale one.
    @Test func aCohortsMembersAreCandidatesUntilItResolves() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        let landed = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        #expect(landed.candidates.keys.map(\.value).sorted() == [1, 2, 3])
        #expect(landed.candidates.values.allSatisfy { $0 == Thresholds().tapWindow })

        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)]))
        #expect(lifted.candidates.isEmpty)
    }

    /// The lockout the live pad shows: a late contact stays on the glass, is no member, and opens
    /// no cohort.
    @Test func aContactLandingAfterTheLandWindowIsNoCandidate() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2)]))
        let late = recogniser.ingest(frame(at: 0.081, [down(3)]))

        #expect(late.candidates.keys.map(\.value).sorted() == [1, 2])
    }

    /// A cohort is judged whole once every member has left, so lifting first decides nothing.
    @Test func aMemberThatLiftedEarlyIsStillACandidate() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let oneUp = recogniser.ingest(frame(at: 0.03, [up(1)]))

        #expect(oneUp.candidates.keys.map(\.value).sorted() == [1, 2, 3])
    }

    /// A wake with no frame in it must end candidacy: nothing more arrives from a resting hand.
    @Test func aWakeAbandoningAStaleCohortEndsItsCandidacies() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let woke = recogniser.wake(at: Thresholds().tapWindow)

        #expect(woke.candidates.isEmpty)
    }

    // MARK: - The four ways a cohort is refused

    @Test func aTapStayingInsideTheTravelCapIsStillATap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [down(1, x: afterTravelling(7.9)), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.acceptances.count == 1)
    }

    @Test func aTapStrayingPastTheTravelCapIsASwipe() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [down(1, x: afterTravelling(8.1)), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.07, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.refusals.map(\.reason) == [.travelled])
    }

    @Test func aTapEndingInsideTheTapWindowIsStillATap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.399, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.acceptances.count == 1)
    }

    @Test func aTapOutlastingTheTapWindowIsAHold() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        let lifted = recogniser.ingest(frame(at: 0.401, [up(1), up(2), up(3)])).recognitions

        #expect(lifted.refusals.map(\.reason) == [.neverLifted])
    }

    @Test func contactsLeavingInsideTheLiftWindowStillLiftedTogether() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [up(1)]))
        let lifted = recogniser.ingest(frame(at: 0.129, [up(2), up(3)])).recognitions

        #expect(lifted.acceptances.count == 1)
    }

    @Test func contactsLeavingBeyondTheLiftWindowDidNotLiftTogether() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))
        _ = recogniser.ingest(frame(at: 0.05, [up(1)]))
        let lifted = recogniser.ingest(frame(at: 0.131, [up(2), up(3)])).recognitions

        #expect(lifted.refusals.map(\.reason) == [.staggeredLift])
    }

    /// Inclusive edge: the wake is set for the instant the window closes, so a strict edge would
    /// leave a wake that does nothing and reschedules nothing.
    @Test func contactsStillDownWhenTheTapWindowClosesAreAHandSettling() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        _ = recogniser.ingest(frame(at: 0, [down(1), down(2), down(3)]))

        let early = recogniser.wake(at: 0.399)
        #expect(early.recognitions.refusals.isEmpty)
        #expect(early.nextWake == Thresholds().tapWindow)

        let due = recogniser.wake(at: 0.400)
        #expect(due.recognitions.refusals.map(\.reason) == [.neverLifted])
        #expect(due.nextWake == nil)
    }

    @Test func aSingleContactSettlingIsNotReportedAtAll() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        _ = recogniser.ingest(frame(at: 0, [down(1)]))

        #expect(recogniser.wake(at: 0.5).recognitions.isEmpty)
    }

    // MARK: - Counting taps into a gesture

    /// Nothing fires without a wake: a trackpad nobody is touching sends nothing.
    @Test func aTapAloneIsNotYetAGesture() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0, on: &recogniser)

        #expect(tapped.recognitions.acceptances.count == 1)
        #expect(tapped.recognitions.gestures.isEmpty)
        #expect(recogniser.wake(at: 0.1).recognitions.gestures.isEmpty)
        #expect(recogniser.wake(at: 0.5).recognitions.gestures == [Gesture(fingers: 3, taps: 1)])
    }

    @Test func twoTapsInsideTheIntervalAreOneDoubleTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        tapping.tap(3, at: 0.2, on: &recogniser)

        #expect(recogniser.wake(at: 0.4).recognitions.gestures.isEmpty)
        #expect(recogniser.wake(at: 0.6).recognitions.gestures == [Gesture(fingers: 3, taps: 2)])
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

            #expect(recogniser.wake(at: 0.8).recognitions.gestures == [Gesture(fingers: fingers, taps: 3)])
        }
    }

    /// The margin as a test: shortening the interval past the slowest recorded triple fails this.
    @Test func theSlowestRecordedTripleTapIsStillOneGesture() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        tapping.tap(3, at: 0.233, on: &recogniser)
        tapping.tap(3, at: 0.466, on: &recogniser)

        #expect(recogniser.wake(at: 0.9).recognitions.gestures == [Gesture(fingers: 3, taps: 3)])
    }

    @Test func twoTapsEitherSideOfTheIntervalAreTwoSingleTaps() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        _ = recogniser.wake(at: 0.4)
        tapping.tap(3, at: 0.5, on: &recogniser)

        #expect(recogniser.wake(at: 1.0).recognitions.gestures == [Gesture(fingers: 3, taps: 1)])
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
            var counted = recogniser.ingest(second.landing).recognitions.gestures
            counted += wake.map { recogniser.wake(at: $0).recognitions.gestures } ?? []
            counted += recogniser.ingest(second.lifting).recognitions.gestures

            return counted + recogniser.wake(at: fallsDueAt + 1.0).recognitions.gestures
        }

        #expect(gestures(wakingAt: nil) == [Gesture(fingers: 3, taps: 1), Gesture(fingers: 3, taps: 1)])
        #expect(gestures(wakingAt: fallsDueAt + 0.005) == gestures(wakingAt: nil))
    }

    /// Both come back from one `ingest` and carry one instant, so their order is the only record of
    /// which came first.
    @Test func aGestureThatFellDueEarlierIsReportedBeforeThisFramesTap() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()
        let fallsDueAt = 0.070 + Thresholds().multiTapInterval

        tapping.tap(3, at: 0, on: &recogniser)

        // Lands before that moment and is accepted after it, with no wake between.
        let second = tapping.tap(3, at: fallsDueAt - 0.010)
        _ = recogniser.ingest(second.landing)

        #expect(recogniser.ingest(second.lifting).recognitions.kinds == [.gesture, .tap])
    }

    @Test func aGestureOfMoreTapsThanAnythingOfferedIsStillEmitted() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        for tap in 0..<5 { tapping.tap(3, at: Double(tap) * 0.2, on: &recogniser) }

        #expect(recogniser.wake(at: 1.5).recognitions.gestures == [Gesture(fingers: 3, taps: 5)])
    }

    @Test func aTapOfADifferentFingerCountEmitsTheGestureItInterrupted() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        tapping.tap(3, at: 0, on: &recogniser)
        let four = tapping.tap(4, at: 0.2, on: &recogniser)

        #expect(four.recognitions.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(recogniser.wake(at: 0.8).recognitions.gestures == [Gesture(fingers: 4, taps: 1)])
    }

    // MARK: - The deadline every call answers with

    @Test func aRecogniserWithNothingPendingNamesNoWake() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        #expect(recogniser.wake(at: 5).nextWake == nil)
    }

    @Test func aPendingGestureNamesItsDeadlineAsTheNextWake() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()

        let tapped = tapping.tap(3, at: 0, on: &recogniser)
        #expect(tapped.nextWake == 0.070 + Thresholds().multiTapInterval)

        let woke = recogniser.wake(at: 0.5)
        #expect(woke.recognitions.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(woke.nextWake == nil)
        #expect(recogniser.wake(at: 0.5).recognitions.isEmpty)   // waking twice is harmless
    }

    /// A resting hand delivers no frames, so only this wake can say when it stopped being a
    /// candidate.
    @Test func anOpenCohortNamesTheTapWindowAsTheNextWake() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)

        let landed = recogniser.ingest(frame(at: 0.5, [down(1), down(2)]))

        #expect(landed.nextWake == 0.5 + Thresholds().tapWindow)
    }

    @Test func theNextWakeIsTheEarlierOfTheTwoDeadlines() {
        var recogniser = TrackpadRecogniser(trackpad: builtInTrackpad)
        var tapping = Tapping()
        let gestureDue = 0.070 + Thresholds().multiTapInterval

        tapping.tap(3, at: 0, on: &recogniser)
        #expect(recogniser.ingest(frame(at: 0.2, [down(4), down(5)])).nextWake == gestureDue)

        let woke = recogniser.wake(at: gestureDue)
        #expect(woke.recognitions.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(woke.nextWake == 0.2 + Thresholds().tapWindow)
    }

    // MARK: - The clock

    /// The times are hours apart to show that a recogniser holds no absolute time of its own.
    @Test func aRecogniserHoldsNoAbsoluteTimeOfItsOwn() {
        var built = TrackpadRecogniser(trackpad: builtInTrackpad)
        var external = TrackpadRecogniser(trackpad: externalTrackpad)

        _ = built.ingest(frame(at: 10, on: 1, [down(1), down(2), down(3)]))
        _ = external.ingest(frame(at: 90_000, on: 2, [down(4), down(5)]))
        let onBuilt = built.ingest(frame(at: 10.07, on: 1, [up(1), up(2), up(3)]))
        let onExternal = external.ingest(frame(at: 90_000.07, on: 2, [up(4), up(5)]))

        #expect(onBuilt.recognitions.acceptances.map(\.fingers) == [3])
        #expect(onExternal.recognitions.acceptances.map(\.fingers) == [2])
    }
}
