import Foundation

/// Contacts on one trackpad that landed together: one act of the hand, and the thing the engine
/// judges. A tap is a stroke that stayed inside the travel cap and ended inside the tap window.
/// Derived from the glass on every read, never stored, so a threshold changed mid-stroke reaches
/// it. Only the engine builds one, so the readings may force-unwrap.
public struct Stroke: Sendable {
    /// At least one, in the order opened, not landing order.
    public let contacts: [Contact]

    public var fingers: Int { contacts.count }

    public var trackpad: TrackpadNumber { contacts[0].trackpad }

    public var landed: Instant { contacts.map(\.landed).min()! }

    public var lifted: Instant? {
        contacts.allSatisfy { $0.lifted != nil } ? contacts.compactMap(\.lifted).max() : nil
    }

    public var duration: TimeInterval? { lifted.map { $0 - landed } }

    public var travel: Millimetres { contacts.map(\.travel).max()! }

    /// Whether the trackpad hid a member rather than the finger leaving.
    var hidden: Bool { contacts.contains(where: \.hidden) }
}
