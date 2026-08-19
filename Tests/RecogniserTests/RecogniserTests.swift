import Foundation
import Testing
import Frames
import Scoring

@testable import Recogniser

/// The recogniser as callers meet it: frames in, recognitions out, one machine per trackpad behind.
@Suite struct RecogniserTests {
    // MARK: - One recogniser per trackpad

    /// Pooled, these five contacts would land in one land window and read as a five-finger tap.
    @Test func contactsOnTwoTrackpadsNeverJoinTheSameTap() {
        var recogniser = Recogniser()

        _ = recogniser.ingest(frame(at: 0, on: 1, [down(1), down(2)]))
        _ = recogniser.ingest(frame(at: 0, on: 2, [down(3), down(4), down(5)]))
        let onFirst = recogniser.ingest(frame(at: 0.07, on: 1, [up(1), up(2)]))
        let onSecond = recogniser.ingest(frame(at: 0.07, on: 2, [up(3), up(4), up(5)]))

        #expect(onFirst.acceptances.map(\.fingers) == [2])
        #expect(onSecond.acceptances.map(\.fingers) == [3])
    }

    @Test func oneWakeReachesEveryTrackpad() {
        var recogniser = Recogniser()
        var tapping = Tapping()

        tapping.tap(3, on: 1, at: 0, through: &recogniser)
        tapping.tap(4, on: 2, at: 0, through: &recogniser)

        #expect(recogniser.wake(at: 0.5).gestures == [
            Gesture(fingers: 3, taps: 1),
            Gesture(fingers: 4, taps: 1),
        ])
    }

    /// Mandatory, not tidiness: a dictionary iterates differently between processes, so without
    /// this order assertions would flap.
    @Test func trackpadsAreWokenInTheOrderTheyWereFirstSeen() {
        var recogniser = Recogniser()
        var tapping = Tapping()

        tapping.tap(3, on: 2, at: 0, through: &recogniser)
        tapping.tap(4, on: 1, at: 0, through: &recogniser)

        #expect(recogniser.wake(at: 0.5).gestures == [
            Gesture(fingers: 3, taps: 1),
            Gesture(fingers: 4, taps: 1),
        ])
    }

    @Test func thresholdsSetAfterATrackpadIsRunningStillReachIt() {
        var recogniser = Recogniser()
        var tapping = Tapping()
        tapping.tap(3, at: 0, through: &recogniser)

        recogniser.thresholds.tapWindow = 0.010

        // The lift arrives far past the shrunken window, so the cohort is abandoned on the way in.
        let tapped = tapping.tap(3, at: 1.0, through: &recogniser)
        #expect(tapped.refusals.map(\.reason) == [.neverLifted])
    }

    // MARK: - What a departure forgets

    /// A departing trackpad never reports its lift, so its cohort could never resolve.
    @Test func forgettingTrackpadsDropsTheCohortsThatWereOnThem() {
        var recogniser = Recogniser()
        _ = recogniser.ingest(frame(at: 0, on: 1, [down(11), down(12), down(13)]))

        recogniser.forgetTrackpads()

        #expect(recogniser.wake(at: 1.0).isEmpty)
    }

    @Test func aTrackpadForgottenAndSeenAgainRecognisesFromScratch() {
        var recogniser = Recogniser()
        var tapping = Tapping()
        _ = recogniser.ingest(frame(at: 0, on: 1, [down(11), down(12), down(13)]))
        recogniser.forgetTrackpads()

        let tapped = tapping.tap(3, at: 1.0, through: &recogniser)

        #expect(tapped.acceptances.map(\.fingers) == [3])
    }

    // MARK: - The next wake, across trackpads

    @Test func wakingBeforeAnyFrameArrivesReportsNothing() {
        var recogniser = Recogniser()

        #expect(recogniser.wake(at: 5).isEmpty)
        #expect(recogniser.nextWake == nil)
    }

    @Test func theNextWakeIsTheEarliestAcrossTrackpads() {
        var recogniser = Recogniser()
        var tapping = Tapping()

        tapping.tap(3, on: 1, at: 0, through: &recogniser)
        tapping.tap(4, on: 2, at: 0.2, through: &recogniser)
        let firstDue = 0.070 + Thresholds().multiTapInterval

        #expect(recogniser.nextWake == firstDue)
        #expect(recogniser.wake(at: firstDue).gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(recogniser.nextWake == 0.2 + 0.070 + Thresholds().multiTapInterval)
    }

    @Test func forgettingTrackpadsClearsTheNextWake() {
        var recogniser = Recogniser()
        _ = recogniser.ingest(frame(at: 0, on: 1, [down(1), down(2)]))

        recogniser.forgetTrackpads()

        #expect(recogniser.nextWake == nil)
    }
}
