import Foundation
import Frames

@testable import Recogniser

/// The 157×97 mm built-in pad most recordings were made on.
let builtInTrackpad = Size(millimetresWide: 157, high: 97)

/// Position is given only by tests about position: travel is measured from each contact's landing.
func down(_ number: Int, x: Double = 0.5, y: Double = 0.6) -> Contact {
    contact(number, x: x, y: y, phase: .down)
}

func up(_ number: Int, x: Double = 0.5, y: Double = 0.6) -> Contact {
    contact(number, x: x, y: y, phase: .lifted)
}

private func contact(_ number: Int, x: Double, y: Double, phase: Contact.Phase) -> Contact {
    Contact(
        number: ContactNumber(value: number),
        position: Point(x: x, y: y),
        phase: phase
    )
}

func frame(at time: TimeInterval, on trackpad: Int = 1, _ contacts: [Contact]) -> Frame {
    Frame(
        trackpad: TrackpadNumber(value: trackpad),
        size: builtInTrackpad,
        time: time,
        contacts: contacts
    )
}

func afterTravelling(_ distance: Millimetres) -> Double {
    0.5 + distance.value / builtInTrackpad.width
}

/// Contact numbers are never reused: a contact that lifts and lands again is a new one.
struct Tapping {
    private var next = 1

    /// The two frames of a tap: `fingers` land together and lift together, well inside every
    /// threshold.
    mutating func tap(
        _ fingers: Int,
        at time: TimeInterval,
        on trackpad: Int = 1
    ) -> (landing: Frame, lifting: Frame) {
        let numbers = Array(next..<(next + fingers))
        next += fingers
        return (
            frame(at: time, on: trackpad, numbers.map { down($0) }),
            frame(at: time + 0.070, on: trackpad, numbers.map { up($0) })
        )
    }

    @discardableResult
    mutating func tap(
        _ fingers: Int,
        at time: TimeInterval,
        on recogniser: inout TrackpadRecogniser
    ) -> [Recognition] {
        let tapped = tap(fingers, at: time)
        _ = recogniser.ingest(tapped.landing)
        return recogniser.ingest(tapped.lifting)
    }

    @discardableResult
    mutating func tap(
        _ fingers: Int,
        on trackpad: Int = 1,
        at time: TimeInterval,
        through recogniser: inout Recogniser
    ) -> [Recognition] {
        let tapped = tap(fingers, at: time, on: trackpad)
        _ = recogniser.ingest(tapped.landing)
        return recogniser.ingest(tapped.lifting)
    }
}
