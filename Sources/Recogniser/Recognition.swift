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
    /// Furthest any one contact strayed from where it landed. Judged first: a swipe whose fingers
    /// also straggled is a swipe.
    public let maxTravel: Millimetres
    /// First lift to last lift. The other judged value.
    public let liftSpread: TimeInterval
    /// First landing to last lift. Reported, never judged: the window is enforced while down.
    public let duration: TimeInterval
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

/// What the recogniser made of the frames it was given, and the instant it settled: the time of the
/// frame that completed it, or the deadline the wake was owed for, never a clock of anyone's own.
public struct Recognition: Sendable {
    public let outcome: Outcome
    /// When it settled, in the event stream's timebase.
    public let time: TimeInterval

    /// The three things the engine can conclude.
    public enum Outcome: Sendable {
        /// A clean tap. Not yet a gesture: the multi-tap interval has to run out first.
        ///
        /// `members` is identity only, so a ripple can land at particular contacts.
        case tapAccepted(CohortMetrics, members: [ContactNumber])
        /// The reason leads: it is the conclusion, and tells whether a threshold or the hand was
        /// wrong.
        case tapRefused(RefusalReason, CohortMetrics)
        /// A gesture that will take no further taps. This is the thing an action hangs off.
        case gesture(Gesture)
    }
}
