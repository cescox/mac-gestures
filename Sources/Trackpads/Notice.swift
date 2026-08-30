/// A fact about the stream, for the app to act on or to word for someone. Anything keyed on a
/// dropped number has to act on its notice: a dropped number is never handed out again, so what
/// such a reader holds is dead.
public enum Notice: Equatable, Sendable {
    /// Every contact's number was dropped; trackpad numbers stand. The system switched the tap off
    /// and back on, and a lift during the gap was never reported.
    case tapReenabled

    /// Every trackpad's number was dropped, and every contact's with it. Stated as the fact, not
    /// its cause: a trackpad left, or the sensor stopped, and both need the same answer.
    case trackpadsForgotten

    /// No number was dropped: a departing trackpad keeps its number. Stopping the sensor still
    /// forgets everything, so the notice above can still arrive.
    case departuresUnwatched
}
