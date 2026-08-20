import Foundation
import Frames
import Recogniser
import Recordings

/// A recording replayed through the real `Recogniser` at its own pace, never a stand-in for it: the
/// frames are exactly what the public stream delivered.
public enum Replay {
    /// Frames are ingested at their recorded times; between them the recogniser is woken at exactly
    /// the instants it names, so arrival times are its own and not a polling grid's.
    public static func tally(
        of recording: Recording, thresholds: Thresholds = Thresholds()
    ) throws -> Tally {
        tally(of: try recording.frames(), thresholds: thresholds)
    }

    /// A slice of frames, scored without cutting the file.
    public static func tally(of frames: [Frame], thresholds: Thresholds = Thresholds()) -> Tally {
        var recogniser = Recogniser(thresholds: thresholds)
        var tally = Tally()
        // When the recogniser last said it next needs waking, taken from every call that can move
        // it.
        var due: TimeInterval?

        // Terminates because deadline comparisons are inclusive: a wake taken at the deadline
        // always settles at least the thing that named it.
        func wake(upTo limit: TimeInterval) {
            while let deadline = due, deadline <= limit {
                let answered = recogniser.wake(at: deadline)
                tally.absorb(answered.recognitions)
                due = answered.nextWake
            }
        }

        for frame in frames {
            wake(upTo: frame.time)
            let answered = recogniser.ingest(frame)
            tally.absorb(answered.recognitions)
            due = answered.nextWake
        }

        // Take the remaining wakes: a recording may end mid-gesture, and where the recorder stopped
        // is arbitrary.
        wake(upTo: .infinity)
        return tally
    }
}
