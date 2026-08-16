import Foundation
import Frames

/// Contact on the glass, read from the frames alone.
///
/// Opens when something lands on a trackpad nothing was touching, closes when the last lifts. No
/// threshold or recogniser is involved, so a count from here cannot make a score a tautology.
public struct Burst: Equatable, Sendable {
    public let trackpad: TrackpadNumber
    public let began: TimeInterval
    public let ended: TimeInterval
    /// The most contacts down at once, the finger count a person would say.
    public let contacts: Int
    /// Indices into the frames read: line numbers less one while a recording is one frame to a
    /// line.
    public let frames: ClosedRange<Int>

    public var duration: TimeInterval { ended - began }

    /// One trackpad at a time: two hands on two pads overlap, and merging them would invent a
    /// burst.
    public static func read(from frames: [Frame]) -> [Burst] {
        var open: [TrackpadNumber: (began: TimeInterval, contacts: Int, from: Int)] = [:]
        var closed: [Burst] = []

        for (index, frame) in frames.enumerated() {
            let down = frame.contacts.count { $0.phase == .down }
            switch (open[frame.trackpad], down) {
            case (nil, 1...):
                open[frame.trackpad] = (frame.time, down, index)
            case let (started?, 1...):
                open[frame.trackpad] = (started.began, max(started.contacts, down), started.from)
            case let (started?, _):
                closed.append(Burst(
                    trackpad: frame.trackpad,
                    began: started.began, ended: frame.time, contacts: started.contacts,
                    frames: started.from...index
                ))
                open[frame.trackpad] = nil
            case (nil, _):
                break
            }
        }

        // A recording can end with a hand still down; the burst ran to the last frame and must be
        // kept.
        if let end = frames.last?.time {
            closed += open.map {
                Burst(
                    trackpad: $0.key, began: $0.value.began, ended: end, contacts: $0.value.contacts,
                    frames: $0.value.from...(frames.count - 1)
                )
            }
        }

        return closed.sorted { ($0.began, $0.trackpad.value) < ($1.began, $1.trackpad.value) }
    }
}
