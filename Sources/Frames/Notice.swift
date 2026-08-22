/// A fact about the stream, stated for the app to act on or to word for someone.
/// Some drop numbers: anything keyed on a dropped number is state about nothing, and has to
/// act on the notice. A dropped number is never reissued, so what a reader holds is dead.
public enum Notice: Equatable, Sendable {
    /// Every contact's number was dropped; trackpad numbers stand. The system switched the tap off
    /// and back on, and a lift during the gap was never reported.
    case tapReenabled

    /// Every trackpad's number was dropped, and every contact's with it. Stated as the fact rather
    /// than its cause: a trackpad left the registry, or the sensor was stopped.
    case trackpadsForgotten

    /// No number was dropped: a departing trackpad keeps its number. Stopping the sensor still
    /// forgets everything, so the notice above can still arrive.
    case departuresUnwatched
}
