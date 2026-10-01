/// What the event filter takes, per finger count: scrolls where a swipe is bound, presses where a
/// click is.
public struct Claims: Equatable, Sendable {
    /// The finger counts whose scrolls are taken.
    public var scrolls: Set<Int>

    /// The finger counts whose presses are taken.
    public var clicks: Set<Int>

    public init(scrolls: Set<Int> = [], clicks: Set<Int> = []) {
        self.scrolls = scrolls
        self.clicks = clicks
    }
}
