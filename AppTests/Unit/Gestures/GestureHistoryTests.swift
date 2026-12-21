import Foundation
import Recognition
import Testing

/// What `GestureHistory` keeps of the engine's gesture events, stamped by a clock the test sets.
@MainActor
@Suite struct GestureHistoryTests {
    private final class Now {
        var date = Date(timeIntervalSinceReferenceDate: 0)
    }

    private let now = Now()

    private func history() -> GestureHistory {
        let now = now
        return GestureHistory(now: { now.date })
    }

    private static func tapped(fingers: Int) -> GestureEvent {
        .tapped(Settled.tap(fingers: fingers), at: 0)
    }

    // MARK: - Every event, in order

    /// A tap of another finger count displaces the count standing; a reader must hear both.
    @Test func aDisplacedCountAndTheTapThatDisplacedItBothReachAReader() {
        let history = history()
        let readUpTo = history.total

        history.heard(.fired(.tap(fingers: 3, count: 1), at: 1))
        history.heard(Self.tapped(fingers: 2))

        #expect(history.events(since: readUpTo).map(Self.said) == ["fired 3F×1", "tapped 2F"])
    }

    @Test func identicalEventsAreCountedApart() {
        let history = history()

        history.heard(Self.tapped(fingers: 3))
        history.heard(Self.tapped(fingers: 3))

        #expect(history.total == 2)
        #expect(history.events(since: 0).count == 2)
    }

    @Test func aReaderIsHandedOnlyWhatArrivedSinceItLastRead() {
        let history = history()
        history.heard(Self.tapped(fingers: 2))
        let readUpTo = history.total

        history.heard(.fired(.tap(fingers: 2, count: 1), at: 1))

        #expect(history.events(since: readUpTo).map(Self.said) == ["fired 2F×1"])
        #expect(history.events(since: history.total).isEmpty)
    }

    // MARK: - How long an event is kept

    @Test func anEventPastItsRetentionIsLetGoWhenTheNextIsHeard() {
        let history = history()
        let first = now.date
        history.heard(Self.tapped(fingers: 2))

        now.date = first.addingTimeInterval(GestureHistory.retention)
        history.heard(Self.tapped(fingers: 3))

        #expect(history.events(since: 0).count == 1)
    }

    @Test func anEventInsideItsRetentionStaysBesideTheNext() {
        let history = history()
        let first = now.date
        history.heard(Self.tapped(fingers: 2))

        now.date = first.addingTimeInterval(GestureHistory.retention / 2)
        history.heard(Self.tapped(fingers: 3))

        #expect(history.events(since: 0).count == 2)
    }

    // MARK: - What the pad reads

    @Test func everyEventIsStampedWithWhenItWasHeard() {
        let history = history()
        let first = now.date
        history.heard(Self.tapped(fingers: 2))
        now.date = first.addingTimeInterval(GestureHistory.retention / 2)
        history.heard(.clicked(Settled.tap(fingers: 3).contacts, at: 0))

        #expect(history.recent.map(\.heard) == [first, now.date])
    }

    @Test func aTapIsKeptAtLeastAsLongAsThePadAcknowledgesIt() {
        #expect(Pad.Ripple.acknowledgement < GestureHistory.retention)
    }

    @Test func aGestureThatLastsIsNotKept() {
        let history = history()
        let stroke = Settled.tap(fingers: 3)

        history.heard(.began(.move(fingers: 3), stroke, by: Slide(Displacement(dx: 0, dy: 0), since: 0), at: 0))
        history.heard(.ended(.move(fingers: 3), stroke.id, at: 0))

        #expect(history.total == 0)
        #expect(history.recent.isEmpty)
    }

    // MARK: -

    private static func said(_ event: GestureEvent) -> String {
        switch event {
        case let .tapped(stroke, _): "tapped \(stroke.fingers)F"
        case let .strayed(stroke, _): "strayed \(stroke.fingers)F"
        case let .clicked(fingers, _): "clicked \(fingers.count)F"
        case let .fired(gesture, _): "fired \(gesture)"
        case let .began(gesture, _, _, _): "began \(gesture)"
        case let .moved(gesture, _, _, _): "moved \(gesture)"
        case let .ended(gesture, _, _): "ended \(gesture)"
        }
    }
}
