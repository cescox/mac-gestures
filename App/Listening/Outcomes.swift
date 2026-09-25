import Foundation
import Observation
import Recognition

/// The engine's outcomes as the views read them: the latest, how many, and the taps still drawn.
///
/// Taps are published apart from the gestures they become: two identical taps change no value, so a
/// view watching for a change would miss the second ring.
@MainActor
@Observable
final class Outcomes {
    /// One tap, and when it was heard about. Holds the stroke itself, not a copy of its positions.
    struct HeardTap {
        let tap: Stroke
        let at: Date
    }

    /// A counter, because two identical outcomes must read as two events and an `Outcome` has no
    /// identity to tell them apart.
    private(set) var count = 0
    private(set) var latest: Outcome?
    private var heardTaps: [HeardTap] = []

    /// Generously past anything the pad draws: how long a ring is worth drawing is the pad's
    /// business.
    static let retention: TimeInterval = 1.0

    private let now: @MainActor () -> Date

    init(now: @escaping @MainActor () -> Date = { Date() }) {
        self.now = now
    }

    func heard(_ outcome: Outcome) {
        let now = self.now()
        if case let .accepted(tap, _) = outcome {
            heardTaps.removeAll { now.timeIntervalSince($0.at) >= Self.retention }
            heardTaps.append(HeardTap(tap: tap, at: now))
        }
        latest = outcome
        count += 1
    }

    func taps(at now: Date) -> [HeardTap] {
        heardTaps.filter { now.timeIntervalSince($0.at) < Self.retention }
    }
}
