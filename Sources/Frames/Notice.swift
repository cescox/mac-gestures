/// A fact about the stream, stated for the app to act on or to word for someone.
/// Most are conditions a reader would otherwise diagnose as a dead trackpad. `.trackpadsForgotten`
/// has to be acted on: anything keyed on a dropped number is state about nothing.
public enum Notice: Equatable, Sendable {
    /// The system switched the tap off and it has been switched back on. Contacts that
    /// lifted while it was off were never reported.
    case tapReenabled
    /// Every trackpad's number was dropped, and every contact's with it. Stated as the fact rather
    /// than its cause: a trackpad left the registry, or the sensor was stopped.
    case trackpadsForgotten
    case departuresUnwatched
}
