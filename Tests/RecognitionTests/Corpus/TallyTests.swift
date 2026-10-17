import Testing

import Recognition

/// The counter the corpus's tables are checked against, held to each rule on frames written here.
@Suite struct TallyTests {
    @Test func fingersThatLiftInsideTheDriftAndTheWindowAreATap() {
        let tally = Tally([
            (.touches([at(1, .began), at(2, .began, middleOfTheGlass + .right * 20)]), 0),
            (.touches([at(1, .ended), at(2, .ended, middleOfTheGlass + .right * 20)]), 0.1),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 2, kind: .tap)])
    }

    @Test func fingersStillDownPastTheTapWindowAreNoTap() {
        let tally = Tally([
            (.touches([at(1, .began)]), 0),
            (.touches([at(1, .ended)]), 1),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .neither)])
    }

    @Test func oneFingerPastTheDriftAloneIsNeitherATapNorASwipe() {
        let wandered = middleOfTheGlass + .right * 5
        let tally = Tally([
            (.touches([at(1, .began), at(2, .began, beside), at(3, .began, farther)]), 0),
            (.touches([at(1, .moved, wandered), at(2, .stationary, beside), at(3, .stationary, farther)]), 0.05),
            (.touches([at(1, .ended, wandered), at(2, .ended, beside), at(3, .ended, farther)]), 0.1),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 3, kind: .neither)])
    }

    /// Judged where the hand crossed the drift, not where it lifted.
    @Test func aHandThatCrossesTheDriftIsASwipeTheWayItCrossed() {
        let tally = Tally([
            (.touches([at(1, .began)]), 0),
            (.touches([at(1, .moved, middleOfTheGlass + .up * 4)]), 0.05),
            (.touches([at(1, .moved)]), 0.1),
            (.touches([at(1, .ended)]), 0.15),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .swipe(.up))])
    }

    @Test func aTouchLeftOutOfAReportHasLifted() {
        let tally = Tally([
            (.touches([at(1, .began)]), 0),
            (.touches([at(2, .began, farther)]), 0.1),
            (.touches([at(2, .ended, farther)]), 0.2),
            (.pressed(.left), 0.3),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .tap), Tally.Burst(fingers: 1, kind: .tap)])
        #expect(tally.heard == [0: 1])
    }

    /// Five fingers tapping are five, not six.
    @Test func aFingerLandingAgainInsideItsBurstIsTheSameFinger() {
        let tally = Tally([
            (.touches([at(1, .began)]), 0),
            (.touches([at(1, .ended)]), 0.02),
            (.touches([at(2, .began, middleOfTheGlass + .right * 1)]), 0.04),
            (.touches([at(2, .ended, middleOfTheGlass + .right * 1)]), 0.1),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .tap)])
    }

    @Test func landingsChainedWithinTheIntervalAreOneBurst() {
        let tally = Tally([
            (.touches([at(1, .began)]), 0),
            (.touches([at(1, .stationary), at(2, .began, beside)]), 0.07),
            (.touches([at(1, .stationary), at(2, .stationary, beside), at(3, .began, farther)]), 0.14),
            (.touches([at(1, .ended), at(2, .ended, beside), at(3, .ended, farther)]), 0.2),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 3, kind: .tap)])
    }

    @Test func aContactInThePalmGuardIsNoFinger() {
        let tally = Tally([
            (.touches([at(1, .began), at(2, .began, brush)]), 0),
            (.pressed(.left), 0.05),
            (.touches([at(1, .ended), at(2, .ended, brush)]), 0.1),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .tap)])
        #expect(tally.heard == [1: 1])
    }

    @Test func aContactAtTheRestingSpotIsNoFingerButIsHeardAlone() {
        let tally = Tally([
            (.touches([at(1, .began, thumb)]), 0),
            (.pressed(.left), 0.5),
            (.touches([at(1, .ended, thumb)]), 1),
            (.touches([at(2, .began, thumb + .up * 3), at(3, .began)]), 1.1),
            (.pressed(.left), 1.15),
            (.touches([at(2, .stationary, thumb + .up * 3), at(3, .ended)]), 1.2),
        ], resting: thumb)

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .tap)])
        #expect(tally.heard == [1: 2])
        #expect(tally.clicks == 1)
    }

    @Test func aTouchAlreadyDownWhenTheFileBeganIsNoFinger() {
        let tally = Tally([
            (.touches([at(1, .stationary, farther), at(2, .began)]), 0),
            (.touches([at(1, .ended, farther), at(2, .ended)]), 0.1),
        ])

        #expect(tally.bursts == [Tally.Burst(fingers: 1, kind: .tap)])
    }

    /// A gap may hide a lift, so nothing down before it is counted after.
    @Test func aGapLiftsEveryTouch() {
        let tally = Tally([
            (.touches([at(1, .began)]), 0),
            (.gap, 0.1),
            (.pressed(.left), 0.2),
        ])

        #expect(tally.heard == [0: 1])
    }

    private let beside = middleOfTheGlass + .right * 20
    private let farther = middleOfTheGlass + .right * 40

    private func at(_ touch: Int, _ phase: Touch.Phase, _ position: Position = middleOfTheGlass) -> Touch {
        Touch(
            identity: touch, trackpad: 1, point: corpusSize.point(of: position), phase: phase,
            size: corpusSize
        )
    }
}

private extension Displacement {
    static let right = Displacement(dx: 1, dy: 0)
    static let up = Displacement(dx: 0, dy: 1)
}
