/// A fact about the stream, for the app to act on or to word for someone. Anything keyed on a
/// dropped number has to act on its notice: a dropped number is never handed out again, so what
/// such a reader holds is dead.
public enum Notice: Equatable, Sendable {
    /// Every contact's number was dropped; trackpad numbers stand. The system switched the tap off
    /// and back on, and a lift during the gap was never reported.
    case tapReenabled

    /// No number was dropped: a trackpad left the registry, and which one is not known. The one
    /// that left says nothing more, so the monitor gives the others a dropout interval to report,
    /// then forgets every contact that stayed silent through it.
    case trackpadLeft

    /// The sensor was stopped: every trackpad's number was dropped, and every contact's with it.
    case trackpadsForgotten

    /// No departure will be announced: departures could not be watched. Stopping the sensor still
    /// forgets everything, so the notice above can still arrive.
    case departuresUnwatched
}
