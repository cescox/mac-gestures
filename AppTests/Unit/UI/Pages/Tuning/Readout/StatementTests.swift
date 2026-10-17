import Foundation
import Recognition
import Testing

/// The readout's statement machine, driven one gesture event at a time: which recognitions push a
/// new statement, which develop the one standing, and that every refusal has words of its own.
/// `after(_:pending:at:)` takes the instant, so every instant asserted on is one a test chose. A
/// hostless run reads `Bundle.main`, so `String(localized:)` answers with its own key; distinct
/// keys still give distinct sentences, which is all that is asserted.
@MainActor
@Suite struct StatementTests {
    /// Crossfading on content would make a double tap followed by an identical one say the same
    /// sentence twice, and the second recognition invisible.
    @Test func twoIdenticalReadingsASecondApartAreTwoStatements() {
        let first = Statement.opening(isListening: true).after(strayed(18), pending: nil, at: Date())
        let second = first.after(strayed(18), pending: nil, at: first.said + 1)

        #expect(first.sentence == second.sentence)
        #expect(first.said != second.said)
    }

    @Test func threeTapsNameOneGestureRatherThanThree() {
        let opened = Date()
        var statement = Statement.opening(isListening: true)

        for tap in 1...3 {
            statement = statement.after(
                tapped(fingers: 3),
                pending: Gesture.tap(fingers: 3, count: tap),
                at: opened + Double(tap) * 0.15
            )
        }
        let pushed = statement.said

        statement = statement.after(
            fired(Gesture.tap(fingers: 3, count: 3)), pending: nil, at: opened + 0.8)

        #expect(statement.said == pushed)
        #expect(pushed == opened + 0.15)
        #expect(isFired(statement.kind, Gesture.tap(fingers: 3, count: 3)))
    }

    /// `heard` is what the ring drains from and `Readout` measures its silence from, so a statement
    /// developing in place re-stamps it and leaves `said` alone. Measured from `said`, the
    /// invitation would land under the fingers of anyone tapping steadily.
    @Test func everyRecognitionIsHeardEvenWhenItDoesNotPushTheStatement() {
        let opened = Date()
        var statement = Statement.opening(isListening: true)

        for tap in 1...5 {
            let at = opened + Double(tap) * 0.15
            statement = statement.after(
                tapped(fingers: 3), pending: Gesture.tap(fingers: 3, count: tap), at: at)
            #expect(statement.heard == at)
            #expect(statement.said == opened + 0.15)
        }
        guard case .counting = statement.kind else {
            Issue.record("a joining tap should leave the line counting, not \(statement.kind)")
            return
        }

        statement = statement.after(
            fired(Gesture.tap(fingers: 3, count: 5)), pending: nil, at: opened + 1.2)

        #expect(statement.heard == opened + 1.2)
        #expect(statement.said == opened + 0.15)
    }

    /// A tap of a different finger count fires the count it displaced and starts its own, both
    /// reaching the line together; naming the new count would hide the gesture that fired.
    @Test func aCountDisplacedByATapOfAnotherFingerCountStaysNamed() {
        let opened = Date()
        let counting = Statement.opening(isListening: true).after(
            tapped(fingers: 3), pending: Gesture.tap(fingers: 3, count: 1), at: opened)

        let arrived = counting.after(
            [fired(Gesture.tap(fingers: 3, count: 1)), tapped(fingers: 4)],
            pending: Gesture.tap(fingers: 4, count: 1), at: opened + 0.15)

        #expect(isFired(arrived.kind, Gesture.tap(fingers: 3, count: 1)))
        #expect(arrived.said == counting.said)
    }

    @Test func aSwipeThatFiredStaysAgainstATapArrivingWithIt() {
        let arrived = Statement.opening(isListening: true).after(
            [fired(Gesture.swipe(fingers: 3, .left)), tapped(fingers: 2)],
            pending: Gesture.tap(fingers: 2, count: 1), at: Date())

        #expect(isFired(arrived.kind, Gesture.swipe(fingers: 3, .left)))
    }

    @Test func aTapArrivingLaterStillStartsItsCount() {
        let opened = Date()
        let standing = Statement.opening(isListening: true).after(
            [fired(Gesture.tap(fingers: 3, count: 1)), tapped(fingers: 4)],
            pending: Gesture.tap(fingers: 4, count: 1), at: opened)

        let next = standing.after(
            [tapped(fingers: 4)], pending: Gesture.tap(fingers: 4, count: 2), at: opened + 0.2)

        guard case let .counting(gesture) = next.kind else {
            Issue.record("a tap arriving later should start a count, not leave \(next.kind)")
            return
        }
        #expect(gesture == Gesture.tap(fingers: 4, count: 2))
    }

    /// With multiple taps off there is no wait to describe, so the line never says it is counting.
    @Test func aTapWithNothingPendingIsNamedAsTheSingleItFiresAndNeverAsCounting() {
        let opened = Date()
        var statement = Statement.opening(isListening: true)

        statement = statement.after(tapped(fingers: 3), pending: nil, at: opened)
        #expect(statement.kind.isStanding)

        statement = statement.after(fired(Gesture.tap(fingers: 3, count: 1)), pending: nil, at: opened)
        #expect(isFired(statement.kind, Gesture.tap(fingers: 3, count: 1)))
        let first = statement.said

        statement = statement.after(tapped(fingers: 3), pending: nil, at: opened + 0.2)
        statement = statement.after(
            fired(Gesture.tap(fingers: 3, count: 1)), pending: nil, at: opened + 0.2)
        #expect(isFired(statement.kind, Gesture.tap(fingers: 3, count: 1)))
        #expect(statement.said != first)
    }

    @Test func aRefusalArrivingDuringACountIsStillShown() {
        let opened = Date()
        let counting = Statement.opening(isListening: true).after(
            tapped(fingers: 3), pending: Gesture.tap(fingers: 3, count: 1), at: opened)

        let refusal = counting.after(strayed(18), pending: nil, at: opened + 0.1)

        guard case .strayed = refusal.kind else {
            Issue.record("a refusal should replace the count, not leave \(refusal.kind)")
            return
        }
        #expect(refusal.said != counting.said)
    }

    @Test func aSwipeIsShownWithItsFingersAndDirection() {
        let opened = Date()
        let counting = Statement.opening(isListening: true).after(
            tapped(fingers: 3), pending: Gesture.tap(fingers: 3, count: 1), at: opened)

        let swipe = counting.after(fired(Gesture.swipe(fingers: 3, .left)), pending: nil, at: opened + 0.1)

        #expect(isFired(swipe.kind, Gesture.swipe(fingers: 3, .left)))
        #expect(swipe.said != counting.said)
        #expect(swipe.sentence.contains("3 Fingers"))
        #expect(swipe.sentence.contains("Swipe Left"))
    }

    /// Only silence returns the line to it: `afterSilence(isListening:at:)`.
    @Test func theInvitationIsNeverReturnedToByAGestureEvent() {
        let opened = Date()
        var statement = Statement.opening(isListening: true)

        for (step, event) in [
            tapped(fingers: 3), fired(Gesture.tap(fingers: 3, count: 1)), strayed(18),
        ].enumerated() {
            statement = statement.after(
                event, pending: Gesture.tap(fingers: 3, count: 1), at: opened + Double(step))
            if case .invitation = statement.kind {
                Issue.record("the line went back to the invitation after a gesture event")
            }
        }
    }

    /// `Readout.StatementLabel`'s dimming and `Readout`'s idle timeout both key off this, so a
    /// reading on the wrong side of it would be dimmed, or expire, when it should not.
    @Test func onlyTheInvitationAndBeingDisabledAreStanding() {
        let standing: [Statement.Kind] = [.invitation, .disabled]
        let events: [Statement.Kind] = [
            .counting(Gesture.tap(fingers: 3, count: 1)),
            .fired(Gesture.tap(fingers: 3, count: 1)),
            .strayed(Millimetres(18)),
        ]

        #expect(standing.allSatisfy { $0.isStanding })
        #expect(events.allSatisfy { !$0.isStanding })
    }

    @Test func aRefusalSaysHowFarTheFingersWent() {
        let near = Statement.opening(isListening: true).after(strayed(9), pending: nil, at: Date()).sentence
        let far = Statement.opening(isListening: true).after(strayed(18), pending: nil, at: Date()).sentence

        #expect(near != far)
        #expect(near.contains("9"))
        #expect(far.contains("18"))
    }

    // MARK: - Listening and silence

    @Test func theOpeningLineFollowsWhetherTheAppIsListening() {
        #expect(Statement.opening(isListening: true).kind.isInvitation)
        #expect(Statement.opening(isListening: false).kind.isDisabled)
        #expect(Statement.opening(isListening: false).said == .distantPast)
    }

    /// Nothing will arrive to replace a stale statement, so switching off overrides it.
    @Test func switchingTheAppOffSaysSoAndSwitchingItOnStartsFresh() {
        let fired = Statement.opening(isListening: true).after(
            fired(Gesture.tap(fingers: 3, count: 1)), pending: nil,
            at: Date(timeIntervalSince1970: 1))
        let off = fired.afterSwitching(isListening: false, at: Date(timeIntervalSince1970: 2))
        let on = off.afterSwitching(isListening: true, at: Date(timeIntervalSince1970: 3))

        #expect(off.kind.isDisabled)
        #expect(off.said == Date(timeIntervalSince1970: 2))
        #expect(on.kind.isInvitation)
        #expect(on.said == Date(timeIntervalSince1970: 3))
    }

    @Test func silenceReturnsAnEventToTheInvitationAndLeavesTheRestStanding() {
        let fired = Statement.opening(isListening: true).after(
            fired(Gesture.tap(fingers: 3, count: 1)), pending: nil,
            at: Date(timeIntervalSince1970: 1))
        let quiet = Date(timeIntervalSince1970: 5)

        let invited = fired.afterSilence(isListening: true, at: quiet)
        #expect(invited.kind.isInvitation)
        #expect(invited.said == quiet)

        #expect(fired.afterSilence(isListening: false, at: quiet).said == fired.said)
        let standing = Statement.opening(isListening: false)
        #expect(standing.afterSilence(isListening: true, at: quiet).said == standing.said)
    }

    // MARK: -

    private func tapped(fingers: Int) -> GestureEvent {
        .tapped(Settled.tap(fingers: fingers), at: 0)
    }

    private func strayed(_ millimetres: Double) -> GestureEvent {
        .strayed(Settled.strayed(travelling: millimetres), at: 0)
    }

    private func fired(_ gesture: Gesture) -> GestureEvent {
        .fired(gesture, at: 0)
    }

    private func isFired(_ kind: Statement.Kind, _ gesture: Gesture) -> Bool {
        if case let .fired(named) = kind { named == gesture } else { false }
    }
}

private extension Statement {
    func after(_ event: GestureEvent, pending: Gesture?, at now: Date) -> Statement {
        after([event], pending: pending, at: now)
    }
}

private extension Statement.Kind {
    var isInvitation: Bool { if case .invitation = self { true } else { false } }
    var isDisabled: Bool { if case .disabled = self { true } else { false } }
}
