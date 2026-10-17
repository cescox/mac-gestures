import Foundation

/// The stream's touch and trackpad identities, numbered and kept between reports. A number is
/// never handed out twice, so a dropped one is dead rather than somebody else's.
struct Numbering {
    private var touches = Counter()
    private var trackpads = Counter()

    /// Each touch as a sample. Touches not in `kept` are forgotten first; a kept one is
    /// remembered however long the stream is silent, so a hidden finger comes back as the contact
    /// it was. The stream reuses an identity only after ending that touch.
    mutating func samples(of reported: [Touch], keeping kept: Set<Int>) -> [Sample] {
        touches.forget(where: { !kept.contains($0) })

        return reported.map { touch in
            // `.touching` is a union of three phases: `contains` would ask for all three.
            let phase: Sample.Phase = touch.phase.isDisjoint(with: .touching) ? .lifted : .down
            return Sample(
                touch: touches.number(for: touch.identity),
                trackpad: TrackpadNumber(value: trackpads.number(for: touch.trackpad)),
                position: touch.size.position(of: touch.point),
                phase: phase,
                began: touch.phase.contains(.began),
                size: touch.size
            )
        }
    }

    /// A lift during a gap in the stream was never reported, so the numbers may stand for fingers
    /// long gone. Trackpad numbers stand.
    mutating func forgetTouches() {
        touches.forgetAll()
    }

    /// For a stop, after which no report names any of them again.
    mutating func forgetAll() {
        trackpads.forgetAll()
        forgetTouches()
    }
}

/// A number for each key; equal keys are the same thing. The count never restarts.
private struct Counter {
    private var assigned: [AnyHashable: Int] = [:]
    private var next = 1

    mutating func number(for key: AnyHashable) -> Int {
        if let known = assigned[key] { return known }
        let fresh = next
        next += 1
        assigned[key] = fresh
        return fresh
    }

    mutating func forget(where isDone: (Int) -> Bool) {
        assigned = assigned.filter { !isDone($0.value) }
    }

    mutating func forgetAll() {
        assigned.removeAll()
    }
}
