import Foundation
import Observation
import Recognition

/// The engine's recent gesture events, in the order it reached them, held for the views so each can
/// handle every one.
///
/// Every event, never only the newest: one read can conclude two, and a view keyed on the newest
/// alone would miss the first. A reader remembers `total` and asks `events(since:)` for the rest.
/// `total` moves on every event because observation reports differences, and two identical taps in
/// a row change no value. Lives here rather than in a view, which comes and goes with the window.
@MainActor
@Observable
final class GestureHistory {
    /// How many gesture events it has ever heard: what a view keys on and hands back to
    /// `events(since:)`.
    private(set) var total = 0

    /// The events still inside `retention`, oldest first, each with when it was heard on the
    /// reader's own clock.
    private(set) var recent: [(event: GestureEvent, heard: Date)] = []

    /// How long an event is kept: past one main-actor turn, and past anything the pad still
    /// acknowledges.
    static let retention: TimeInterval = 1.0

    /// What an event is stamped with as it is heard: the wall clock, unless a test sets the time.
    private let now: @MainActor () -> Date

    init(now: @escaping @MainActor () -> Date = { Date() }) {
        self.now = now
    }

    func heard(_ event: GestureEvent) {
        switch event {
        case .began, .moved, .ended:
            // No view shows a gesture that lasts, and `moved` arrives at the report rate: kept,
            // they would wake every view for nothing.
            return
        case .tapped, .strayed, .clicked, .fired:
            break
        }
        let now = self.now()
        recent.removeAll { now.timeIntervalSince($0.heard) >= Self.retention }
        recent.append((event, now))
        total += 1
    }

    /// Every event heard after the `total`th, oldest first. One past its retention is gone, which
    /// no view lives to see.
    func events(since total: Int) -> [GestureEvent] {
        recent.suffix(max(0, min(self.total - total, recent.count))).map(\.event)
    }
}
