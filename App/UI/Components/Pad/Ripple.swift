import SwiftUI

/// Everything a tap sets moving: the dot's squash and flare, and the ring the tap sheds. One
/// `duration` scales the whole motion, so a faster ripple keeps its shape.
enum Ripple {
    /// One whole squash, rebound and shed.
    private static let duration: TimeInterval = 0.24
    /// How long a tap holds at full brightness after the rebound, so it is seen to have fired.
    private static let dwell: TimeInterval = 0.35
    /// How long a tap stays at full brightness: the ripple, then the dwell. The fade after is the
    /// pad's.
    static let staysLitFor: TimeInterval = duration + dwell

    /// The dot is at its smallest here. The size change is over early, so taps can overlap.
    private static let squashEnd = 0.12
    private static let reboundEnd = 0.33

    static let minScale: CGFloat = 0.74

    /// Down to the squashed look; the flare rides the same animation so fill and size stay
    /// together.
    static let squashing = Animation.easeInOut(duration: duration * squashEnd)
    static let rebounding = Animation.easeOut(duration: duration * (reboundEnd - squashEnd))

    /// The ring's whole flight. It leaves at the moment of impact, never off the rebound: a tap
    /// must be one onset the eye can count, and a delayed ring would space the onsets of fast
    /// double taps evenly and stop them reading as two taps.
    static let flying = Animation.easeOut(duration: duration)
    /// The ring's fade over the same flight. A ring dies with the ripple, so there is nothing to
    /// dim it in step with.
    static let dying = Animation.linear(duration: duration)
}
