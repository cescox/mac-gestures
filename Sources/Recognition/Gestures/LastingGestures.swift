import Foundation

/// Follows the gestures that last, today only the move, reading the glass and never writing it.
/// A move ends exactly once, when the glass lets its hand go, or when the thresholds change.
struct LastingGestures {
    private struct Move {
        let gesture: Gesture
        let id: Stroke.ID
        var following: [Contact]

        var ids: [Contact.ID] { following.map(\.id) }

        /// Nil when a finger lifted, or one came back from a dropout, which moves the hand nothing.
        mutating func step(to now: [Contact?]) -> Displacement? {
            defer { following = zip(following, now).map { then, current in current ?? then } }
            let down = now.compactMap { $0 }.filter { $0.ended == nil }
            guard down.count == following.count else { return nil }
            let steps = zip(following, down).compactMap { then, current in
                then.ended == nil ? current.position - then.position : nil
            }
            guard !steps.isEmpty else { return nil }
            let step = Displacement(median: steps)
            return step.distance > 0 ? step : nil
        }
    }

    private var moves: [Move] = []

    /// A hand with a finger reported gone begins nothing: a dropout cannot be told from a lift,
    /// and a move begun from a lifting hand presses and lets go at once, a click nobody made.
    mutating func begin(_ hand: Stroke, at now: Instant) -> [GestureEvent] {
        guard hand.contacts.allSatisfy({ $0.ended == nil }) else { return [] }
        let gesture = Gesture.move(fingers: hand.fingers)
        moves.append(Move(gesture: gesture, id: hand.id, following: hand.contacts))
        let slide = Contact.slide(of: hand.contacts)
        return [.began(gesture, hand, by: slide, at: now)]
    }

    /// A move begun this very report is not here yet, so none is stepped twice.
    mutating func step(following glass: Glass, at now: Instant) -> [GestureEvent] {
        moves.indices.compactMap { index in
            moves[index].step(to: glass.follow(moves[index].ids).contacts)
                .map { .moved(moves[index].gesture, moves[index].id, by: $0, at: now) }
        }
    }

    /// Call before the glass settles its strokes, while it still keeps their fingers to ask about.
    mutating func end(by now: Instant, following glass: Glass) -> [GestureEvent] {
        end(at: moves.map { move in
            glass.follow(move.ids).letGo.flatMap { $0.at <= now ? $0.lifted : nil }
        })
    }

    /// For a threshold change: the fingers stay down, so only the recogniser can end the move.
    mutating func endAll(at now: Instant) -> [GestureEvent] {
        end(at: moves.map { _ in now })
    }

    func deadline(following glass: Glass) -> Instant? {
        moves.compactMap { glass.follow($0.ids).letGo?.at }.min()
    }

    private mutating func end(at instants: [Instant?]) -> [GestureEvent] {
        let ended = zip(moves, instants).compactMap { move, at in
            at.map { GestureEvent.ended(move.gesture, move.id, at: $0) }
        }
        moves = zip(moves, instants).filter { $0.1 == nil }.map(\.0)
        return ended
    }
}
