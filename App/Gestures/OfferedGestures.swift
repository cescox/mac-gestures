import enum Recognition.Direction
import struct Recognition.Gesture

/// What the product lets someone bind an action to: which finger counts, how many taps deep, which
/// ways a swipe may go, the click, and Middle Drag — laid out for a page as boxes of rows.
///
/// The engine decides none of this: a gesture outside the offer finds nothing to run. The pages and
/// the bound actions both read `boxes(fingers:)`, so a gesture cannot be stored under a key no row
/// binds.
enum OfferedGestures {
    /// The finger counts an action can be bound to. One and two are pointing and scrolling, which
    /// belong to the system. Leaving them out is what makes recognising them harmless: a gesture of
    /// one or two finds nothing here to run. `TapRun.offered` in `ScoreTests` must match.
    static let fingerCounts = [3, 4, 5]

    /// How many taps deep a gesture may be bound. The recogniser counts without a ceiling; this
    /// stops where the corpus scores.
    static let tapCounts = 1...3

    /// The directions a swipe may be bound in, in row order, the horizontal pair first.
    static let directions: [Direction] = [.left, .right, .up, .down]

    /// One box of rows on a gesture page: every gesture of one kind the page offers, in row order.
    struct GestureBox: Hashable {
        let gestures: [Gesture]

        /// The rows on show: every one, or every one but the double and triple taps while Multiple
        /// taps are off. A row not shown is not unbound; what is bound to it stays stored.
        func shown(isMultiTapOn: Bool) -> [Gesture] {
            guard !isMultiTapOn else { return gestures }
            return gestures.filter { gesture in
                switch gesture.kind {
                case let .tap(count): count == 1
                case .click, .swipe, .move: true
                }
            }
        }
    }

    /// The boxes of one finger count's page in drawing order: the click, the taps, Middle Drag,
    /// then the swipes. Middle Drag is the moving hand bound to the middle button.
    static func boxes(fingers: Int) -> [GestureBox] {
        [
            GestureBox(gestures: [.click(fingers: fingers)]),
            GestureBox(gestures: tapCounts.map { .tap(fingers: fingers, count: $0) }),
            GestureBox(gestures: [.move(fingers: fingers)]),
            GestureBox(gestures: directions.map { .swipe(fingers: fingers, $0) }),
        ]
    }

    /// Every gesture the product offers, in the pages' row order.
    static let all: [Gesture] = fingerCounts.flatMap { boxes(fingers: $0).flatMap(\.gestures) }
}
