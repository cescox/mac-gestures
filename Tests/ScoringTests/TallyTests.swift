import Frames
import Scoring
import Testing
@testable import Recogniser

/// The scoreboard's counting on awkward recognitions, which no recording asks: a streak broken and
/// resumed, a refusal counted under two reasons.
@Suite struct TallyTests {
    @Test func aTallyWithNothingInItCountsNothing() {
        let tally = Tally()

        #expect(tally.gestures.isEmpty)
        #expect(tally.streaks.isEmpty)
        #expect(tally.refusals.isEmpty)
    }

    @Test func repeatsOfTheSameGestureCollapseIntoOneStreak() {
        let tally = tallied(.gesture(three), .gesture(three), .gesture(three))

        #expect(tally.streaks == [Streak(3, taps: 1, times: 3)])
    }

    @Test func aGestureBetweenTwoRepeatsBreaksTheStreakRatherThanVanishing() {
        let tally = tallied(.gesture(three), .gesture(four), .gesture(three), .gesture(three))

        #expect(tally.streaks == [
            Streak(3, taps: 1, times: 1),
            Streak(4, taps: 1, times: 1),
            Streak(3, taps: 1, times: 2),
        ])
    }

    @Test func theSameFingersAtADifferentTapCountIsADifferentStreak() {
        let tally = tallied(.gesture(three), .gesture(Gesture(fingers: 3, taps: 2)))

        #expect(tally.streaks == [Streak(3, taps: 1, times: 1), Streak(3, taps: 2, times: 1)])
    }

    @Test func refusalsAreCountedByFingerCountAndReasonTogether() {
        let tally = tallied(
            .tapRefused(cohort(fingers: 3), .travelled),
            .tapRefused(cohort(fingers: 3), .travelled),
            .tapRefused(cohort(fingers: 3), .staggeredLift),
            .tapRefused(cohort(fingers: 4), .travelled)
        )

        #expect(tally.refusals[RefusalKind(fingers: 3, reason: .travelled)] == 2)
        #expect(tally.refusals[RefusalKind(fingers: 3, reason: .staggeredLift)] == 1)
        #expect(tally.refusals[RefusalKind(fingers: 4, reason: .travelled)] == 1)
    }

    /// One and two fingers are pointing and scrolling; a score over them would report false fires.
    @Test func whatThePointerDoesIsNotCountedAgainstTheProduct() {
        let tally = tallied(
            .gesture(Gesture(fingers: 1, taps: 1)),
            .gesture(Gesture(fingers: 2, taps: 1)),
            .gesture(three),
            .tapRefused(cohort(fingers: 2), .travelled),
            .tapRefused(cohort(fingers: 3), .travelled)
        )

        #expect(tally.offeredGestures == [three])
        #expect(tally.offeredRefusals == 1)
    }

    // MARK: - Recognitions written by hand

    private let three = Gesture(fingers: 3, taps: 1)
    private let four = Gesture(fingers: 4, taps: 1)

    /// All at the same instant; times are the corpus's question.
    private func tallied(_ outcomes: Recognition.Outcome...) -> Tally {
        var tally = Tally()
        tally.absorb(outcomes.map { Recognition(time: 0, outcome: $0) })
        return tally
    }

    /// Only the finger count matters here; `@testable` keeps the metrics' initialiser internal.
    private func cohort(fingers: Int) -> CohortMetrics {
        CohortMetrics(fingers: fingers, duration: 0, liftSpread: 0, maxTravel: 0, span: 0)
    }
}
