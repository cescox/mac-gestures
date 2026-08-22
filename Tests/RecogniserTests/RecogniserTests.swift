import Foundation
import Testing
import Authoring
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

        #expect(onFirst.recognitions.acceptances.map(\.fingers) == [2])
        #expect(onSecond.recognitions.acceptances.map(\.fingers) == [3])
    }

    @Test func oneWakeReachesEveryTrackpad() {
        var recogniser = Recogniser()
        var tapping = Tapping()

        tapping.tap(3, on: 1, at: 0, through: &recogniser)
        tapping.tap(4, on: 2, at: 0, through: &recogniser)

        #expect(recogniser.wake(at: 0.5).recognitions.gestures == [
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

        #expect(recogniser.wake(at: 0.5).recognitions.gestures == [
            Gesture(fingers: 3, taps: 1),
            Gesture(fingers: 4, taps: 1),
        ])
    }

    // MARK: - What a departure forgets

    /// A departing trackpad never reports its lift, so its cohort could never resolve.
    @Test func forgettingTrackpadsDropsTheCohortsThatWereOnThem() {
        var recogniser = Recogniser()
        _ = recogniser.ingest(frame(at: 0, on: 1, [down(11), down(12), down(13)]))

        recogniser.forgetTrackpads()

        #expect(recogniser.wake(at: 1.0).recognitions.isEmpty)
    }

    @Test func aTrackpadForgottenAndSeenAgainRecognisesFromScratch() {
        var recogniser = Recogniser()
        var tapping = Tapping()
        _ = recogniser.ingest(frame(at: 0, on: 1, [down(11), down(12), down(13)]))
        recogniser.forgetTrackpads()

        let tapped = tapping.tap(3, at: 1.0, through: &recogniser)

        #expect(tapped.recognitions.acceptances.map(\.fingers) == [3])
    }

    // MARK: - The next wake, across trackpads

    @Test func wakingBeforeAnyFrameArrivesReportsNothing() {
        var recogniser = Recogniser()

        let woke = recogniser.wake(at: 5)
        #expect(woke.recognitions.isEmpty)
        #expect(woke.nextWake == nil)
    }

    /// A frame reaches one trackpad, so the deadline must be the earliest across all of them.
    @Test func theNextWakeIsTheEarliestAcrossTrackpads() {
        var recogniser = Recogniser()
        var tapping = Tapping()
        let firstDue = 0.070 + Thresholds().multiTapInterval

        tapping.tap(3, on: 1, at: 0, through: &recogniser)
        let second = tapping.tap(4, on: 2, at: 0.2, through: &recogniser)
        #expect(second.nextWake == firstDue)

        let woke = recogniser.wake(at: firstDue)
        #expect(woke.recognitions.gestures == [Gesture(fingers: 3, taps: 1)])
        #expect(woke.nextWake == 0.2 + 0.070 + Thresholds().multiTapInterval)
    }

    @Test func forgettingTrackpadsClearsTheNextWake() {
        var recogniser = Recogniser()
        _ = recogniser.ingest(frame(at: 0, on: 1, [down(1), down(2)]))

        recogniser.forgetTrackpads()

        #expect(recogniser.wake(at: 5).nextWake == nil)
    }

    // MARK: - The candidates, across trackpads

    /// The union is safe because a contact number is never handed out twice, on any trackpad.
    @Test func theCandidatesAreEveryTrackpadsTogether() {
        var recogniser = Recogniser()

        _ = recogniser.ingest(frame(at: 0, on: 1, [down(1), down(2)]))
        let landed = recogniser.ingest(frame(at: 0.05, on: 2, [down(3)]))

        #expect(landed.candidates.keys.map(\.value).sorted() == [1, 2, 3])
        #expect(landed.candidates[ContactNumber(value: 1)] == Thresholds().tapWindow)
        #expect(landed.candidates[ContactNumber(value: 3)] == 0.05 + Thresholds().tapWindow)
    }
}
