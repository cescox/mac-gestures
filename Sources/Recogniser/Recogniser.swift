import Foundation
import Frames

/// Reads deliberate taps out of the frames arriving from every trackpad in use, one recogniser
/// each. No clock of its own: every time arrives with a frame or `wake(at:)`, in the event stream's
/// timebase; a wall clock would agree until a sleep.
public struct Recogniser {
    /// Fixed at construction and applying to every trackpad: no cohort can be judged by two values.
    private let thresholds: Thresholds

    /// In first-seen order, which a dictionary would not keep: two gestures resolving on one wake
    /// would swap places between runs.
    private var trackpads: [(number: TrackpadNumber, recogniser: TrackpadRecogniser)] = []

    public init(thresholds: Thresholds = Thresholds()) {
        self.thresholds = thresholds
    }

    /// Reads one frame, and answers with whatever it completed, who is still a candidate to be one
    /// tap, and when this next needs waking. Deadline and candidates are across every trackpad, or
    /// a timer wound on one trackpad's answer would lose another's gesture.
    public mutating func ingest(
        _ frame: Frame
    ) -> (recognitions: [Recognition], candidates: [ContactNumber: TimeInterval], nextWake: TimeInterval?) {
        let index: Int
        if let known = trackpads.firstIndex(where: { $0.number == frame.trackpad }) {
            index = known
        } else {
            trackpads.append(
                (frame.trackpad, TrackpadRecogniser(trackpad: frame.size, thresholds: thresholds))
            )
            index = trackpads.count - 1
        }

        let recognitions = trackpads[index].recogniser.ingest(frame).recognitions
        return (recognitions, candidates, earliestWake)
    }

    /// Moves time on without a frame, for every trackpad at once. A gesture must fire when no frame
    /// will ever come to carry it, so something has to call this at the deadline answered. Waking
    /// early or twice is harmless.
    public mutating func wake(
        at time: TimeInterval
    ) -> (recognitions: [Recognition], candidates: [ContactNumber: TimeInterval], nextWake: TimeInterval?) {
        var recognitions: [Recognition] = []
        for index in trackpads.indices {
            recognitions += trackpads[index].recogniser.wake(at: time).recognitions
        }
        return (recognitions, candidates, earliestWake)
    }

    /// The earliest owed across every trackpad: one timer serves them all. Asked of the machines
    /// that own it, after the mutation and on its own line, never in the same expression.
    private var earliestWake: TimeInterval? {
        trackpads.compactMap { $0.recogniser.nextWake }.min()
    }

    /// Every contact still a candidate to be one tap, anywhere, with when its cohort's window
    /// closes. One answer across trackpads is safe because a contact number is never handed out
    /// twice, which also makes the collision branch below unreachable.
    private var candidates: [ContactNumber: TimeInterval] {
        trackpads.reduce(into: [:]) { union, trackpad in
            union.merge(trackpad.recogniser.candidates) { kept, _ in kept }
        }
    }

    /// Drops every trackpad, and whatever was on the glass with it. Call on a departure or a gap in
    /// the stream with contacts down: a lift lost in a gap leaves a contact down for ever. Answers
    /// with nothing, so a caller holding a copy of the deadline or candidates must clear it.
    public mutating func forgetTrackpads() {
        trackpads.removeAll()
    }
}
