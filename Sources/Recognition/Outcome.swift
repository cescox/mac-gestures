
/// The three things the engine can conclude, each carrying the instant it settled: the time of the
/// report that completed it, or the deadline the wake was owed for. One channel keeps the order: a
/// tap is answered before the gesture it becomes, whatever order the cases are declared in.
public enum Outcome: Sendable {
    /// What an action hangs off: a tap sequence at its deadline, or a swipe past the drift.
    case fired(Gesture, at: Instant)
    /// A clean tap, with its stroke so a ring lands in the right places. Not yet a gesture: the
    /// multi-tap interval has to run out first.
    case accepted(Stroke, at: Instant)
    /// A stroke that was not a tap, published only when travel alone failed it: inside the tap
    /// window, a stroke that strayed too far otherwise looks like nothing happening.
    case refused(Stroke, at: Instant)

    public var at: Instant {
        switch self {
        case let .fired(_, at), let .accepted(_, at), let .refused(_, at): at
        }
    }
}
