/// What the user meant: a finger count and a kind, the key an action is bound to. Nothing narrows
/// it to the counts the product offers.
public enum Gesture: Hashable, Sendable, CustomStringConvertible {
    /// A press of the trackpad with that many fingers, a count in `clickFingerCounts`. Made at the
    /// release, and only if the hand did not slide while it was held.
    case click(fingers: Int)

    /// The finger counts a press is a click with: three and up. With one or two fingers,
    /// tap-to-click turns a tap into a button press, so a press says nothing about what the fingers
    /// did.
    public static let clickFingerCounts: PartialRangeFrom<Int> = 3...

    /// Taps of one finger count on one trackpad, inside the multi-tap interval.
    case taps(fingers: Int, count: Int)

    /// Fingers that landed together and went far enough one way while still on the glass. Fired at
    /// the crossing, so it has no count and never waits.
    case swipe(fingers: Int, Direction)

    /// Which kind of gesture it is, for a consumer that only needs to tell a swipe from a tap. Not
    /// iterable on purpose: what a consumer does per kind differs per kind, so a loop would hide a
    /// switch.
    public enum Kind: Hashable, Sendable {
        case click
        case taps
        case swipe
    }

    /// Which kind this is.
    public var kind: Kind {
        switch self {
        case .click: .click
        case .taps: .taps
        case .swipe: .swipe
        }
    }

    /// How many contacts each stroke of it was made of. Every kind has one.
    public var fingers: Int {
        switch self {
        case let .click(fingers): fingers
        case let .taps(fingers, _): fingers
        case let .swipe(fingers, _): fingers
        }
    }

    /// `3F×2` tapped twice, `3F←` swiped left, `3F●` clicked.
    public var description: String {
        switch self {
        case let .click(fingers): "\(fingers)F●"
        case let .taps(fingers, count): "\(fingers)F×\(count)"
        case let .swipe(fingers, direction): "\(fingers)F\(Self.arrow(direction))"
        }
    }

    private static func arrow(_ direction: Direction) -> String {
        switch direction {
        case .up: "↑"
        case .down: "↓"
        case .left: "←"
        case .right: "→"
        }
    }
}
