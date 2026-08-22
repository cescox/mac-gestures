import Foundation
import Frames

/// The 157×97 mm built-in pad most recordings were made on.
public let builtInTrackpad = Size(millimetresWide: 157, high: 97)

/// The external trackpad, for the tests about two trackpads that differ.
public let externalTrackpad = Size(millimetresWide: 156, high: 110)

/// Position is given only by tests about position: travel is measured from each contact's landing.
public func down(_ number: Int, x: Double = 0.5, y: Double = 0.6) -> Contact {
    contact(number, x: x, y: y, phase: .down)
}

public func up(_ number: Int, x: Double = 0.5, y: Double = 0.6) -> Contact {
    contact(number, x: x, y: y, phase: .lifted)
}

private func contact(_ number: Int, x: Double, y: Double, phase: Contact.Phase) -> Contact {
    Contact(
        number: ContactNumber(value: number),
        position: Point(x: x, y: y),
        phase: phase
    )
}

public func afterTravelling(_ distance: Millimetres) -> Double {
    0.5 + distance.value / builtInTrackpad.width
}

/// A size is named only by a test about the size itself; everything else takes the built-in
/// trackpad, so a millimetre means one thing in every suite.
public func frame(
    at time: TimeInterval,
    on trackpad: Int = 1,
    size: Size = builtInTrackpad,
    _ contacts: [Contact]
) -> Frame {
    Frame(
        trackpad: TrackpadNumber(value: trackpad),
        size: size,
        time: time,
        contacts: contacts
    )
}

/// Taps whole hands on the glass, with contact numbers nobody has used before: a contact that lifts
/// and lands again is a new one.
public struct Tapping {
    private var next = 1

    public init() {}

    /// The two frames of a tap: `fingers` land together and lift together, well inside every
    /// threshold.
    public mutating func tap(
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
}
