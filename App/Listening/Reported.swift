import Foundation
import Observation
import Recognition
import Trackpads

/// What the engine last reported, held where a view can reach it.
///
/// Taps are published apart from the gestures they become: two identical taps change no value, so a
/// view watching for a change would miss the second ring.
@MainActor
@Observable
final class Reported {
    /// One tap, and when it was heard about. Holds the stroke itself, not a copy of its positions.
    struct Rung {
        let tap: Stroke
        let at: Date
    }

    /// A counter, because two identical outcomes must read as two events and an `Outcome` has no
    /// identity to tell them apart.
    private(set) var count = 0
    private(set) var latest: Outcome?
    private var taps: [Rung] = []

    /// Generously past anything the pad draws: how long a ring is worth drawing is the pad's
    /// business.
    static let retention: TimeInterval = 1.0

    func heard(_ outcome: Outcome) {
        let now = Date()
        if case let .accepted(tap, _) = outcome {
            taps.removeAll { now.timeIntervalSince($0.at) >= Self.retention }
            taps.append(Rung(tap: tap, at: now))
        }
        latest = outcome
        count += 1
    }

    func rung(at now: Date) -> [Rung] {
        taps.filter { now.timeIntervalSince($0.at) < Self.retention }
    }
}
