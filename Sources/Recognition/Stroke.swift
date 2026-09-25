import Foundation

/// Contacts on one trackpad that landed together: one act of the hand, and the thing the engine
/// judges. A tap is a stroke that stayed inside the drift and ended inside the tap window.
/// Derived from the glass on every read, never stored, so a threshold changed mid-stroke reaches
/// it. A caller may write one as a literal; the initialiser says what that holds.
public struct Stroke: Sendable {
    /// At least one, in the order opened, not landing order.
    public let contacts: [Contact]

    /// When its tap window closes: the first landing plus the tap window, one instant for every
    /// member. Nil only for a stroke that landed inside the palm guard, which never had a window.
    /// One that can no longer tap reads as an instant already behind it, so a reader draws from how
    /// much of the window is left.
    public let tapWindowCloses: Instant?

    /// A stroke as a caller states it, for a fixture written as a literal. Nothing checks the
    /// contacts against each other or the window: the author is stating a reading, not making one.
    /// No contacts at all is a programmer error.
    public init(contacts: [Contact], tapWindowCloses: Instant?) {
        self.contacts = contacts
        self.tapWindowCloses = tapWindowCloses
    }

    public var fingers: Int { contacts.count }

    public var trackpad: TrackpadNumber { contacts[0].trackpad }

    public var landed: Instant { contacts.map(\.landed).min()! }

    public var lifted: Instant? {
        contacts.allSatisfy { $0.lifted != nil } ? contacts.compactMap(\.lifted).max() : nil
    }

    public var travel: Millimetres { contacts.map(\.travel).max()! }

    /// Not `travel`: one finger wandering moves that outright, and this by its share.
    public var displacement: Displacement {
        let fingers = Double(contacts.count)
        let each = contacts.map { $0.position - $0.origin }
        return Displacement(
            dx: Millimetres(each.reduce(0) { $0 + $1.dx.value } / fingers),
            dy: Millimetres(each.reduce(0) { $0 + $1.dy.value } / fingers)
        )
    }

    /// Whether it can never be a tap, however long it is kept: it lifted after its window closed,
    /// or landed in the guard. A stroke still down inside its window is not yet ruled out.
    var canNeverTap: Bool {
        guard let tapWindowCloses else { return true }
        return lifted.map { $0 > tapWindowCloses } ?? false
    }

    /// Whether it can still be a tap: inside its window, and no member has swiped. Not the opposite
    /// of `canNeverTap`: a swiped stroke is judged nothing but settles like one that could tap,
    /// since a swiping hand lifts whole and is not held for a return.
    var canTap: Bool {
        !canNeverTap && !contacts.contains(where: \.swiped)
    }

    var landedInTheGuard: Bool { tapWindowCloses == nil }

    /// Whether the fingers have gone past `drift` together: the centroid's way against the
    /// allowance. One allowance draws this line and `strayed(past:)`'s: a finger's travel is never
    /// shorter than the centroid's, so a stroke that swiped has always strayed too far to tap.
    func movedTogether(past drift: Millimetres) -> Bool {
        displacement.distance > drift
    }

    /// Whether any one contact has strayed past `drift` from where it landed. One that has without
    /// moving together is refused for its travel.
    func strayed(past drift: Millimetres) -> Bool {
        travel > drift
    }
}
