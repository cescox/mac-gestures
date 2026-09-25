import Foundation
import Recognition

/// The stream's clock read beside the reader's at one moment, to convert between instants and
/// dates. Valid until a sleep: the stream's clock stops while the machine sleeps.
struct Anchor {
    let instant: Instant
    let date: Date

    /// How far the clocks may read apart before the pair is re-read: wider than a report's
    /// latency, or one instant would convert to a new date each time; far narrower than a sleep.
    static let tolerance: TimeInterval = 0.05

    /// When `instant` falls on the reader's clock.
    func date(of instant: Instant) -> Date {
        date.addingTimeInterval(instant - self.instant)
    }

    /// When `date` falls on the stream's clock.
    func instant(of date: Date) -> Instant {
        instant + date.timeIntervalSince(self.date)
    }

    /// Whether `instant`, read at `now`, converts to within `tolerance` of it, either way.
    func agrees(with instant: Instant, at now: Date) -> Bool {
        abs(now.timeIntervalSince(date(of: instant))) <= Self.tolerance
    }
}
