import Foundation
import Recognition
import Testing

/// What `Outcomes` keeps of the engine's outcomes: each counted, the latest held, and each accepted
/// tap until its retention ends.
@MainActor
@Suite struct OutcomesTests {
    private final class Now {
        var date = Date(timeIntervalSinceReferenceDate: 0)
    }

    private let now = Now()

    private func outcomes() -> Outcomes {
        let now = now
        return Outcomes(now: { now.date })
    }

    private static func accepted(fingers: Int) -> Outcome {
        .accepted(Settled.tap(fingers: fingers), at: 0)
    }

    /// Two identical outcomes are two occurrences: a view keys a ring on the count.
    @Test func identicalOutcomesAreCountedApart() {
        let outcomes = outcomes()

        outcomes.heard(Self.accepted(fingers: 3))
        outcomes.heard(Self.accepted(fingers: 3))

        #expect(outcomes.count == 2)
    }

    @Test func aTapIsReadBackForItsRetentionAndNoLonger() {
        let outcomes = outcomes()
        let heard = now.date

        outcomes.heard(Self.accepted(fingers: 2))

        #expect(outcomes.taps(at: heard).map(\.at) == [heard])
        let justInside = heard.addingTimeInterval(Outcomes.retention - 0.001)
        #expect(outcomes.taps(at: justInside).map(\.at) == [heard])
        #expect(outcomes.taps(at: heard.addingTimeInterval(Outcomes.retention)).isEmpty)
    }

    /// A tap past its retention is let go as the next is heard, so the list never grows without
    /// bound.
    @Test func aTapPastItsRetentionIsLetGoWhenTheNextIsHeard() {
        let outcomes = outcomes()
        let first = now.date
        outcomes.heard(Self.accepted(fingers: 2))

        now.date = first.addingTimeInterval(Outcomes.retention)
        outcomes.heard(Self.accepted(fingers: 3))

        #expect(outcomes.taps(at: first).map(\.at) == [now.date])
    }

    @Test func aTapInsideItsRetentionStaysBesideTheNext() {
        let outcomes = outcomes()
        let first = now.date
        outcomes.heard(Self.accepted(fingers: 2))

        now.date = first.addingTimeInterval(Outcomes.retention / 2)
        outcomes.heard(Self.accepted(fingers: 3))

        #expect(outcomes.taps(at: now.date).map(\.at) == [first, now.date])
    }

    @Test func onlyAnAcceptedTapIsKept() {
        let outcomes = outcomes()

        outcomes.heard(.fired(.taps(fingers: 3, count: 1), at: 0))

        #expect(outcomes.taps(at: now.date).isEmpty)
        #expect(outcomes.count == 1)
        guard case .fired? = outcomes.latest else {
            Issue.record("The gesture is not the latest outcome")
            return
        }
    }
}
