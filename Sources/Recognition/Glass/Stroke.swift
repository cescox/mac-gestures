import Foundation

/// Contacts on one trackpad that landed together, from landing to lifting: what the engine judges.
/// Worked out afresh on every call, so a threshold changed mid-stroke reaches it.
public struct Stroke: Identifiable, Sendable {
    public var id: Contact.ID { contacts[0].id }

    /// At least one, in the order opened, not landing order.
    public let contacts: [Contact]

    /// One instant for every member; nil only for a stroke that landed in the palm guard.
    public let tapWindowCloses: Instant?

    public private(set) var chance = Chance.closed

    /// Whether what a stroke's hand does next can still make a gesture, and until when: what the
    /// pad lights a hand by.
    public enum Chance: Sendable, Equatable {
        /// While the button is held: letting go would click.
        case open
        /// Kept once past for a stroke still down: nothing falls due at the close to change it.
        case closes(Instant)
        case closed
    }

    /// A stroke with no press under way. No contacts at all traps on the first property read.
    public init(contacts: [Contact], tapWindowCloses: Instant?) {
        self.init(contacts: contacts, tapWindowCloses: tapWindowCloses, pressWouldClick: false)
    }

    init(contacts: [Contact], tapWindowCloses: Instant?, pressWouldClick: Bool) {
        self.contacts = contacts
        self.tapWindowCloses = tapWindowCloses
        chance = chance(givenAPressThatWouldClick: pressWouldClick)
    }

    public var fingers: Int { contacts.count }

    public var trackpad: TrackpadNumber { contacts[0].trackpad }

    public var landed: Instant { contacts.map(\.landed).min()! }

    public var lifted: Instant? {
        contacts.allSatisfy { $0.lifted != nil } ? contacts.compactMap(\.lifted).max() : nil
    }

    /// Like `lifted`, but a hidden finger's end counts: what settling reads.
    var ended: Instant? {
        contacts.allSatisfy { $0.ended != nil } ? contacts.compactMap(\.ended).max() : nil
    }

    public var travel: Millimetres { contacts.map(\.travel).max()! }

    /// Not `travel`: one finger wandering moves that outright, and this by its share.
    public var displacement: Displacement {
        Displacement(averaging: contacts.map { $0.position - $0.origin })
    }

    /// A stroke still down has not, however long: that is decided at its lift.
    var outlived: Bool {
        guard let tapWindowCloses else { return true }
        return ended.map { $0 > tapWindowCloses } ?? false
    }

    /// Not the opposite of `outlived`: a stroke that crossed or pressed in its window cannot tap,
    /// yet settles at its lift as a tap would.
    var canTap: Bool {
        !outlived && crossed == nil && !wasPressed
    }

    public var crossed: Instant? { contacts.compactMap(\.crossed).min() }

    var wasPressed: Bool { contacts.contains(where: \.wasPressed) }

    /// Its `chance`, given whether the press under way would click.
    private func chance(givenAPressThatWouldClick wouldClick: Bool) -> Chance {
        if contacts.contains(where: \.held) { return wouldClick ? .open : .closed }
        if crossed != nil { return .closed }
        guard canTap, let tapWindowCloses else { return .closed }
        return .closes(tapWindowCloses)
    }

    var landedInTheGuard: Bool { tapWindowCloses == nil }

    /// One that crossed has always strayed: no distance is too far for a tap yet short of a swipe.
    func strayed(past drift: Millimetres) -> Bool {
        travel > drift
    }
}
