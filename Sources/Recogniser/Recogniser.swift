import Foundation
import Frames

/// Reads deliberate taps out of the frames arriving from every trackpad in use, one recogniser
/// each. No clock of its own: every time arrives with a frame or `wake(at:)`, in the event stream's
/// timebase; a wall clock would agree until a sleep.
public struct Recogniser {
    /// Applies to every trackpad, including those already running.
    public var thresholds: Thresholds {
        didSet {
            for index in trackpads.indices { trackpads[index].recogniser.thresholds = thresholds }
        }
    }

    /// In first-seen order, which a dictionary would not keep: two gestures resolving on one wake
    /// would swap places between runs.
    private var trackpads: [(number: TrackpadNumber, recogniser: TrackpadRecogniser)] = []

    public init(thresholds: Thresholds = Thresholds()) {
        self.thresholds = thresholds
    }

    /// Reads one frame, and returns whatever it completed. A trackpad is taken up the first time
    /// one of its frames arrives, since nothing announces it.
    public mutating func ingest(_ frame: Frame) -> [Recognition] {
        let index: Int
        if let known = trackpads.firstIndex(where: { $0.number == frame.trackpad }) {
            index = known
        } else {
            trackpads.append(
                (frame.trackpad, TrackpadRecogniser(trackpad: frame.size, thresholds: thresholds))
            )
            index = trackpads.count - 1
        }
        return trackpads[index].recogniser.ingest(frame)
    }

    /// Moves time on without a frame, for every trackpad at once. A gesture must fire when no frame
    /// will ever come to carry it, so something has to call this when `nextWake` says. Waking early
    /// or twice is harmless.
    public mutating func wake(at time: TimeInterval) -> [Recognition] {
        var recognitions: [Recognition] = []
        for index in trackpads.indices {
            recognitions.append(contentsOf: trackpads[index].recogniser.wake(at: time))
        }
        return recognitions
    }

    /// When this next needs waking, in the event stream's timebase; nil when nothing is pending.
    /// Re-read after any mutating call. The caller schedules a timer for `nextWake - frame.time`,
    /// so the delay is a difference inside one timebase.
    public var nextWake: TimeInterval? {
        trackpads.compactMap { $0.recogniser.nextWake }.min()
    }

    /// Drops every trackpad, and whatever was on the glass with it. Call on a trackpad departure:
    /// nothing here can notice it, and a departed contact never reports its lift, so its cohort
    /// could never resolve. Every trackpad goes, since a departure cannot be tied to one.
    public mutating func forgetTrackpads() {
        trackpads.removeAll()
    }
}
