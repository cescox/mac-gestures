import Foundation

/// Contacts on one trackpad that landed together and lifted together, stayed inside the travel cap,
/// and were done inside the duration cap. The product's central noun: a tap is made of some of the
/// contacts on the pad.
public struct Tap: Sendable {
    /// The contacts that made it, all on one trackpad, all lifted. Only the engine builds a tap,
    /// from a group it has judged, which is what lets the properties below index and force-unwrap.
    public let contacts: [Contact]

    public var fingers: Int { contacts.count }

    public var trackpad: TrackpadNumber { contacts[0].trackpad }

    public var travel: Millimetres { contacts.map(\.travel).max()! }

    /// The tap's own instant, and what the multi-tap interval is counted from.
    public var lifted: Instant { contacts.compactMap(\.lifted).max()! }

    public var duration: TimeInterval { lifted - contacts.map(\.landed).min()! }
}
