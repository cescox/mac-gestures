import Foundation
import Frames

/// Reads deliberate taps out of the frames arriving from every trackpad in use, one recogniser
/// each. No clock of its own: every time arrives with a frame or `wake(at:)`, in the event stream's
/// timebase; a wall clock would agree until a sleep.
public struct Recogniser {
    /// Fixed at construction and applying to every trackpad: no cohort can be judged by two values.
    private let thresholds: Thresholds

    /// One recogniser per trackpad in first-seen order, which a dictionary would not keep: two
    /// gestures resolving on one wake would swap places between runs. The deadline is stored beside
    /// it, written only by `drive`, which is the only way into a trackpad's recogniser.
    private var trackpads: [
        (number: TrackpadNumber, recogniser: TrackpadRecogniser, nextWake: TimeInterval?)
    ] = []

    public init(thresholds: Thresholds = Thresholds()) {
        self.thresholds = thresholds
    }

    /// Reads one frame, and answers with whatever it completed and when this next needs waking. The
    /// deadline is across every trackpad: a timer wound on one's answer would lose another's.
    public mutating func ingest(
        _ frame: Frame
    ) -> (recognitions: [Recognition], nextWake: TimeInterval?) {
        let index: Int
        if let known = trackpads.firstIndex(where: { $0.number == frame.trackpad }) {
            index = known
        } else {
            trackpads.append(
                (frame.trackpad, TrackpadRecogniser(trackpad: frame.size, thresholds: thresholds), nil)
            )
            index = trackpads.count - 1
        }

        let recognitions = drive(index) { $0.ingest(frame) }
        return (recognitions, earliestWake)
    }

    /// Moves time on without a frame, for every trackpad at once. A gesture must fire when no frame
    /// will ever come to carry it, so something has to call this at the deadline answered. Waking
    /// early or twice is harmless.
    public mutating func wake(
        at time: TimeInterval
    ) -> (recognitions: [Recognition], nextWake: TimeInterval?) {
        var recognitions: [Recognition] = []
        for index in trackpads.indices {
            recognitions += drive(index) { $0.wake(at: time) }
        }
        return (recognitions, earliestWake)
    }

    /// The one way into a trackpad's recogniser, and the one place its deadline is written: a call
    /// made directly would leave `earliestWake` naming an instant already settled.
    private mutating func drive(
        _ index: Int,
        _ call: (inout TrackpadRecogniser) -> (recognitions: [Recognition], nextWake: TimeInterval?)
    ) -> [Recognition] {
        let answered = call(&trackpads[index].recogniser)
        trackpads[index].nextWake = answered.nextWake
        return answered.recognitions
    }

    /// The earliest owed across every trackpad: one timer serves them all. Read after `drive` has
    /// stored what came back, on its own line, never in the same expression.
    private var earliestWake: TimeInterval? {
        trackpads.compactMap(\.nextWake).min()
    }

    /// Drops every trackpad, and whatever was on the glass with it. Call on a trackpad departure: a
    /// departed contact never reports its lift, so its cohort could never resolve. Answers with
    /// nothing: nothing is owed afterwards.
    public mutating func forgetTrackpads() {
        trackpads.removeAll()
    }
}
