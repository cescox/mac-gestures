import Foundation
import Recognition
import Testing

/// The readout's statement machine, driven one outcome at a time: which recognitions push a
/// new statement, which develop the one standing, and that every refusal has words of its own.
/// A hostless run reads `Bundle.main`, so `String(localized:)` answers with its own key; distinct
/// keys still give distinct sentences, which is all that is asserted.
@MainActor
@Suite struct StatementTests {
    /// Crossfading on content would make a double tap followed by an identical one say the same
    /// sentence twice, and the second recognition invisible.
    @Test func twoIdenticalReadingsASecondApartAreTwoStatements() {
        let first = Statement.invitation.after(travelled(18), pending: nil, at: Date())
        let second = first.after(travelled(18), pending: nil, at: first.said + 1)

        #expect(first.sentence == second.sentence)
        #expect(first.said != second.said)
    }

    @Test func threeAcceptedTapsNameOneGestureRatherThanThree() {
        let opened = Date()
        var statement = Statement.invitation

        for tap in 1...3 {
            statement = statement.after(
                tapped(fingers: 3),
                pending: Gesture.taps(fingers: 3, count: tap),
                at: opened + Double(tap) * 0.15
            )
        }
        let pushed = statement.said

        statement = statement.after(
            fired(Gesture.taps(fingers: 3, count: 3)), pending: nil, at: opened + 0.8)

        #expect(statement.said == pushed)
        #expect(pushed == opened + 0.15)
        #expect(isFired(statement.reading, Gesture.taps(fingers: 3, count: 3)))
    }

    /// `heard` is what the ring drains from and `Readout` measures its silence from, so a statement
    /// developing in place re-stamps it and leaves `said` alone. Measured from `said`, the
    /// invitation would land under the fingers of anyone tapping steadily.
    @Test func everyRecognitionIsHeardEvenWhenItDoesNotPushTheStatement() {
        let opened = Date()
        var statement = Statement.invitation

        for tap in 1...5 {
            let at = opened + Double(tap) * 0.15
            statement = statement.after(
                tapped(fingers: 3), pending: Gesture.taps(fingers: 3, count: tap), at: at)
            #expect(statement.heard == at)
            #expect(statement.said == opened + 0.15)
        }
        guard case .counting = statement.reading else {
            Issue.record("a joining tap should leave the line counting, not \(statement.reading)")
            return
        }

        statement = statement.after(
            fired(Gesture.taps(fingers: 3, count: 5)), pending: nil, at: opened + 1.2)

        #expect(statement.heard == opened + 1.2)
        #expect(statement.said == opened + 0.15)
    }

    /// A different finger count is a different gesture, so it pushes; the displaced one is still
    /// named.
    @Test func aGestureDisplacedByADifferentFingerCountIsStillNamed() {
        let opened = Date()
        var statement = Statement.invitation.after(
            tapped(fingers: 3), pending: Gesture.taps(fingers: 3, count: 1), at: opened)
        let began = statement.said

        statement = statement.after(
            tapped(fingers: 4), pending: Gesture.taps(fingers: 4, count: 1), at: opened + 0.15)
        #expect(statement.said != began)

        statement = statement.after(
            fired(Gesture.taps(fingers: 3, count: 1)), pending: nil, at: opened + 0.15)

        #expect(isFired(statement.reading, Gesture.taps(fingers: 3, count: 1)))
    }

    /// With multiple taps off there is no wait to describe, so the line never says it is counting.
    @Test func aTapWithNothingPendingIsNamedAsTheSingleItFiresAndNeverAsCounting() {
        let opened = Date()
        var statement = Statement.invitation

        statement = statement.after(tapped(fingers: 3), pending: nil, at: opened)
        #expect(statement.reading.isStanding)

        statement = statement.after(fired(Gesture.taps(fingers: 3, count: 1)), pending: nil, at: opened)
        #expect(isFired(statement.reading, Gesture.taps(fingers: 3, count: 1)))
        let first = statement.said

        statement = statement.after(tapped(fingers: 3), pending: nil, at: opened + 0.2)
        statement = statement.after(
            fired(Gesture.taps(fingers: 3, count: 1)), pending: nil, at: opened + 0.2)
        #expect(isFired(statement.reading, Gesture.taps(fingers: 3, count: 1)))
        #expect(statement.said != first)
    }

    @Test func aRefusalArrivingDuringACountIsStillShown() {
        let opened = Date()
        let counting = Statement.invitation.after(
            tapped(fingers: 3), pending: Gesture.taps(fingers: 3, count: 1), at: opened)

        let refusal = counting.after(travelled(18), pending: nil, at: opened + 0.1)

        guard case .travelled = refusal.reading else {
            Issue.record("a refusal should replace the count, not leave \(refusal.reading)")
            return
        }
        #expect(refusal.said != counting.said)
    }

    @Test func aSwipeIsShownWithItsFingersAndDirection() {
        let opened = Date()
        let counting = Statement.invitation.after(
            tapped(fingers: 3), pending: Gesture.taps(fingers: 3, count: 1), at: opened)

        let swipe = counting.after(fired(Gesture.swipe(fingers: 3, .left)), pending: nil, at: opened + 0.1)

        #expect(isFired(swipe.reading, Gesture.swipe(fingers: 3, .left)))
        #expect(swipe.said != counting.said)
        #expect(swipe.sentence.contains("3 Fingers"))
        #expect(swipe.sentence.contains("Swipe Left"))
    }

    /// Only silence returns the line to the invitation, by assigning it directly.
    @Test func theInvitationIsNeverReturnedToByAnOutcome() {
        let opened = Date()
        var statement = Statement.invitation

        for (step, outcome) in [
            tapped(fingers: 3), fired(Gesture.taps(fingers: 3, count: 1)), travelled(18),
        ].enumerated() {
            statement = statement.after(
                outcome, pending: Gesture.taps(fingers: 3, count: 1), at: opened + Double(step))
            if case .invitation = statement.reading {
                Issue.record("the line went back to the invitation after an outcome")
            }
        }
    }

    /// `Readout.StatementLabel`'s dimming and `Readout`'s idle timeout both key off this, so a
    /// reading on the wrong side of it would be dimmed, or expire, when it should not.
    @Test func onlyTheInvitationAndBeingDisabledAreStanding() {
        let standing: [Statement.Reading] = [.invitation, .disabled]
        let events: [Statement.Reading] = [
            .counting(Gesture.taps(fingers: 3, count: 1)),
            .fired(Gesture.taps(fingers: 3, count: 1)),
            .travelled(Millimetres(18)),
        ]

        #expect(standing.allSatisfy { $0.isStanding })
        #expect(events.allSatisfy { !$0.isStanding })
    }

    @Test func aRefusalSaysHowFarTheFingersWent() {
        let near = Statement.invitation.after(travelled(9), pending: nil, at: Date()).sentence
        let far = Statement.invitation.after(travelled(18), pending: nil, at: Date()).sentence

        #expect(near != far)
        #expect(near.contains("9"))
        #expect(far.contains("18"))
    }

    // MARK: -

    private func tapped(fingers: Int) -> Outcome {
        .accepted(Settled.tap(fingers: fingers), at: 0)
    }

    private func travelled(_ millimetres: Double) -> Outcome {
        .refused(Settled.refusal(travelling: millimetres), at: 0)
    }

    private func fired(_ gesture: Gesture) -> Outcome {
        .fired(gesture, at: 0)
    }

    private func isFired(_ reading: Statement.Reading, _ gesture: Gesture) -> Bool {
        if case let .fired(named) = reading { named == gesture } else { false }
    }
}
