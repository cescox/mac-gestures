/// What the user meant: a finger count and a kind, the key an action is bound to. Nothing narrows
/// it to the counts the product offers.
public struct Gesture: Hashable, Sendable, CustomStringConvertible {
    /// For a click, the hand pressed with, which can span strokes.
    public let fingers: Int
    public let kind: Kind

    public enum Kind: Hashable, Sendable {
        /// Taps of one finger count on one trackpad, inside the multi-tap interval.
        case tap(count: Int)

        /// Fired at the crossing, so it has no count and never waits.
        case swipe(Direction)

        /// At the release, unless the fingers slid or it was Tap to Click's.
        case click

        /// The one kind that lasts.
        case move
    }

    public init(fingers: Int, kind: Kind) {
        self.fingers = fingers
        self.kind = kind
    }

    public static func tap(fingers: Int, count: Int) -> Self {
        Self(fingers: fingers, kind: .tap(count: count))
    }

    public static func swipe(fingers: Int, _ direction: Direction) -> Self {
        Self(fingers: fingers, kind: .swipe(direction))
    }

    public static func click(fingers: Int) -> Self {
        Self(fingers: fingers, kind: .click)
    }

    public static func move(fingers: Int) -> Self {
        Self(fingers: fingers, kind: .move)
    }

    /// `3F×2` tapped twice, `3F←` swiped left, `3F●` clicked.
    public var description: String {
        switch kind {
        case let .tap(count): "\(fingers)F×\(count)"
        case let .swipe(direction): "\(fingers)F\(Self.arrow(direction))"
        case .click: "\(fingers)F●"
        case .move: "\(fingers)F⇄"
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
