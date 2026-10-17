import Recognition
import Recordings

/// The debug build's scaffolding as one value, so it goes as one piece and everything that reads a
/// part reads it through one optional.
struct DebugTools {
    let log: DebugLog
    /// Nil when Application Support cannot be reached, since there is then nowhere to write one.
    let recording: Recording?
    let summary: DebugSummary
    /// The keys that mark the recording from anywhere, installed for as long as this is held.
    let marker: RecordingMarker

    /// What one read of the engine was given, or nil for a deadline it was moved on to, and what
    /// the read left on the glass. The log reads the glass only while it writes.
    @MainActor
    func heard(_ said: TrackpadEvent?, at time: Instant, leaving glass: () -> [Contact]) {
        if let said {
            recording?.take(said, at: time)
            summary.record(said)
            log.report(said, at: time)
        }
        if log.isOn { log.report(glass(), at: time) }
    }

    /// One gesture event the engine reached.
    @MainActor
    func heard(_ event: GestureEvent) {
        log.report(event)
        recording?.take(event)
        summary.record(event)
    }
}
