import enum Recognition.Direction
import enum Recognition.Gesture

/// What the product lets someone bind an action to: which finger counts, how many taps deep, which
/// ways a swipe may go, and the click — laid out for a page as boxes of rows.
///
/// The engine decides none of this: a gesture outside the offer finds nothing to run.
enum OfferedGestures {
    /// The finger counts an action can be bound to. One and two are pointing and scrolling, which
    /// belong to the system. Leaving them out is what makes recognising them harmless: a gesture of
    /// one or two finds nothing here to run. `Run.offered` in `ScoreTests` must match.
    static let fingerCounts = [3, 4, 5]

    /// How many taps deep a gesture may be bound. The recogniser counts without a ceiling; this
    /// stops where the corpus scores.
    static let tapCounts = 1...3

    /// The directions a swipe may be bound in, in row order, the horizontal pair first.
    static let directions: [Direction] = [.left, .right, .up, .down]

    /// One box of rows on a gesture page: its kind, and every gesture of that kind it offers, in
    /// row order.
    struct Box: Equatable {
        let kind: Gesture.Kind
        let gestures: [Gesture]

        /// The rows on show: every one, or only the single tap while Multiple taps are off. A row
        /// not shown is not unbound; what is bound to it stays stored.
        func shown(isMultiTapOn: Bool) -> [Gesture] {
            kind == .taps && !isMultiTapOn ? Array(gestures.prefix(1)) : gestures
        }
    }

    /// The boxes of one finger count's page in drawing order: the click, then the taps, then the
    /// swipes.
    static func boxes(fingers: Int) -> [Box] {
        [
            Box(kind: .click, gestures: [.click(fingers: fingers)]),
            Box(kind: .taps, gestures: tapCounts.map { .taps(fingers: fingers, count: $0) }),
            Box(kind: .swipe, gestures: directions.map { .swipe(fingers: fingers, $0) }),
        ]
    }

    static func gestures(fingers: Int) -> [Gesture] {
        boxes(fingers: fingers).flatMap(\.gestures)
    }

    /// Every gesture the product offers, in the pages' row order.
    static let all: [Gesture] = fingerCounts.flatMap(gestures(fingers:))
}
