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

        // Terminates because deadline comparisons are inclusive: a wake taken at `nextWake` always
        // settles at least the thing that named it.
        func wake(upTo limit: TimeInterval) {
            while let due = recogniser.nextWake, due <= limit {
                tally.absorb(recogniser.wake(at: due), at: due)
            }
        }

        for frame in frames {
            wake(upTo: frame.time)
            tally.absorb(recogniser.ingest(frame), at: frame.time)
        }

        // Take the remaining wakes: a recording may end mid-gesture, and where the recorder stopped
        // is arbitrary.
        wake(upTo: .infinity)
        return tally
    }
}
