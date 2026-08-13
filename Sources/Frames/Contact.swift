/// A contact's number, unique for as long as that contact is on the glass. Its own type:
/// contacts and trackpads both number from 1, so a shared type would let
/// `frame.trackpad == frame.contacts[0].number` compile.
public struct ContactNumber: Hashable, Sendable, CustomStringConvertible {
    public let value: Int
    public var description: String { "#\(value)" }

    public init(value: Int) { self.value = value }
}

/// One thing touching a trackpad, with a position. What it is, and whether it is part of a
/// gesture, is a conclusion drawn elsewhere.
public struct Contact: Sendable {
    /// The stream's phases collapse to this. A contact may be `.lifted` without ever having been
    /// `.down`: a touch cancelled in the frame it first appears in arrives already gone.
    public enum Phase: Sendable {
        case down
        case lifted
    }

    /// Keyed on identity, never on position: a contact that lifts and lands again is a new
    /// contact.
    public let number: ContactNumber
    public let position: Point
    public let phase: Phase

    public init(number: ContactNumber, position: Point, phase: Phase) {
        self.number = number
        self.position = position
        self.phase = phase
    }
}
