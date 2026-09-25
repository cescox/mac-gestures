import Foundation
import Recognition

/// The step from what the stream said to the engine's own words: readings in, samples out, with the
/// numbering and the count of touches down kept between calls. Public so readings kept on disk
/// replay through it. Scoring does not come through here: a replayed touch keeps the number the
/// file gave it, however long the stream went quiet.
public struct Sampling {
    /// A touch is one thing the stream tracks; a trackpad is one piece of hardware. A touch goes
    /// stale on its own, which is why only its numbering expires: a trackpad number is dropped only
    /// by `forgetAll`, when listening stops.
    private var touches = Numbering.Expiring()
    private var trackpads = Numbering()

    /// How many touches the last report said were on the glass, whichever trackpad sent it: a
    /// scroll event does not say which sent it either.
    public private(set) var touchesDown = 0

    /// How long a touch is remembered after the stream last mentioned it: the ceiling on how long a
    /// finger may rest. Unreported for longer, it comes back with a fresh number as a new tap
    /// candidate. Too long, and one finger inherits another's number.
    private static let touchMemory: TimeInterval = 2

    public init() {}

    /// A touch outlives its lift: the trackpad ends and begins it again while the finger stays put,
    /// so it goes only once `touchMemory` has passed without a word of it.
    public mutating func samples(from readings: [Reading], at time: Instant) -> [Sample] {
        touches.forgetAnythingNotSeen(since: time - Self.touchMemory)

        let samples = readings.map { reading in
            // `.touching` is AppKit's own began|moved|stationary union, so this asks whether any
            // bit is still on the glass; `contains` would ask for all three.
            let phase: Sample.Phase =
                reading.phase.intersection(.touching).isEmpty ? .lifted : .down
            return Sample(
                touch: Touch(value: touches.number(for: reading.identity, at: time)),
                trackpad: TrackpadNumber(value: trackpads.number(for: reading.trackpad)),
                position: reading.size.position(of: reading.position),
                phase: phase,
                size: reading.size
            )
        }
        touchesDown = samples.count { $0.phase == .down }
        return samples
    }

    /// A gap in the stream makes the last report about nothing. Trackpad numbers stand.
    public mutating func forgetTouches() {
        touches.forgetAll()
        touchesDown = 0
    }

    /// For a stop, after which no report names any of them again.
    public mutating func forgetAll() {
        trackpads.forgetAll()
        forgetTouches()
    }
}
