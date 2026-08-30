
/// The three things the engine can conclude, each carrying the instant it settled: the time of the
/// report that completed it, or the deadline the wake was owed for. One channel keeps the order: a
/// tap precedes the gesture it becomes.
public enum Outcome: Sendable {
    /// A clean tap, carrying the contacts that made it so a ring lands in the right places at the
    /// right instant. Not yet a gesture: the multi-tap interval has to run out first.
    case tap(Tap, at: Instant)
    /// A swipe, not a tap. The one refusal published, and only where travel is the whole reason the
    /// group failed: a contact's own timeline cannot show it. A group that also outlasted the
    /// window says nothing here, since its `expires` said it first.
    case travelled(Millimetres, at: Instant)
    /// What an action hangs off.
    case gesture(Gesture, at: Instant)
}
