/// What the user meant: a finger count and a kind, the key an action is bound to. Nothing narrows
/// it to the counts the product offers.
public enum Gesture: Hashable, Sendable, CustomStringConvertible {
    /// Taps of one finger count on one trackpad, inside the multi-tap interval.
    case taps(fingers: Int, count: Int)

    /// How many contacts each stroke of it was made of. Every kind has one.
    public var fingers: Int {
        switch self {
        case let .taps(fingers, _): fingers
        }
    }

    /// `3F×2` tapped twice.
    public var description: String {
        switch self {
        case let .taps(fingers, count): "\(fingers)F×\(count)"
        }
    }
}
