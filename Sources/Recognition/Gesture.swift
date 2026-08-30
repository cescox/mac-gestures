
/// What the user meant: taps of one finger count on one trackpad inside the multi-tap interval, the
/// thing an action is bound to. Nothing narrows it to the counts the product offers.
public struct Gesture: Hashable, Sendable, CustomStringConvertible {
    public let fingers: Int
    /// How many taps it is made of. A double tap is two.
    public let taps: Int

    /// `3F×2` tapped twice.
    public var description: String { "\(fingers)F×\(taps)" }

    public init(fingers: Int, taps: Int) {
        self.fingers = fingers
        self.taps = taps
    }
}
