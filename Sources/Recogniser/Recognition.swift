import Foundation
import Frames

/// Why a cohort was not a tap.
public enum RefusalReason: Hashable, Sendable {
    /// A contact strayed further than the travel cap. A swipe, not a tap.
    case travelled
    /// The contacts left too far apart to have lifted together.
    case staggeredLift
    /// The contacts were still down when the tap window ran out. A hand settling.
    case neverLifted
}

/// Everything measurable about one cohort's life, reported for a refusal as well as an acceptance.
/// It carries no position on the glass: nothing may decide what a contact is from where it sits,
/// and a field kept only to be reported is how something eventually does.
public struct CohortMetrics: Sendable {
    public let fingers: Int
    /// First landing to last lift. Reported, never judged: the window is enforced while down.
    public let duration: TimeInterval
    /// First lift to last lift.
    public let liftSpread: TimeInterval
    /// Furthest any one contact strayed from where it landed.
    public let maxTravel: Millimetres
    /// Widest gap between any two contacts at landing. Judged against nothing.
    public let span: Millimetres
}

/// What the user meant. Not narrowed to the counts the product offers: what can be bound is a
/// judgement about binding, not about what was done.
public struct Gesture: Hashable, Sendable, CustomStringConvertible {
    public let fingers: Int
    /// How many taps it is made of. A double tap is two.
    public let taps: Int

    /// `3F×2` is three fingers tapped twice, the notation gestures are counted in.
    public var description: String { "\(fingers)F×\(taps)" }

    public init(fingers: Int, taps: Int) {
        self.fingers = fingers
        self.taps = taps
    }
}

/// What the recogniser made of the frames it was given.
public enum Recognition: Sendable {
    /// A clean tap. Not yet a gesture: the multi-tap interval has to run out first.
    case tapAccepted(CohortMetrics)
    case tapRefused(CohortMetrics, RefusalReason)
    /// A gesture that will take no further taps. This is the thing an action hangs off.
    case gesture(Gesture)
}
