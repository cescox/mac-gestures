/// What the event filter takes, per finger count: scrolls where a swipe is bound, presses where a
/// click is.
public struct Claims: Equatable, Sendable {
    /// The finger counts whose scrolls are taken.
    public var scrolls: Set<Int>

    /// The finger counts whose presses are taken, never fewer than three: one- and two-finger
    /// presses are macOS's tap-to-click and secondary click.
    public var presses: Set<Int> {
        didSet { presses = Self.fromThreeFingers(presses) }
    }

    public init(scrolls: Set<Int> = [], presses: Set<Int> = []) {
        self.scrolls = scrolls
        self.presses = Self.fromThreeFingers(presses)
    }

    /// Whether the presses of `fingers` are taken: the one rule, for the filter and the monitor.
    public func takesPresses(of fingers: Int) -> Bool {
        presses.contains(fingers)
    }

    private static func fromThreeFingers(_ counts: Set<Int>) -> Set<Int> {
        counts.filter { $0 >= 3 }
    }
}
