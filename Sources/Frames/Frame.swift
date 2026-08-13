import Foundation

/// A trackpad's number, as the touch stream tells trackpads apart. A number rather than an
/// identity: it cannot be joined to the registry's hardware.
public struct TrackpadNumber: Hashable, Sendable, CustomStringConvertible {
    public let value: Int
    public var description: String { "#\(value)" }

    public init(value: Int) { self.value = value }
}

/// One trackpad's contacts at one instant: the unit at the seam. The live stream and a replayed
/// recording both build frames, so neither owns the vocabulary.
public struct Frame: Sendable {
    /// A number, never the hardware: the stream's numbering cannot be joined to the registry.
    /// Contacts reporting no trackpad share one number of their own; dropping them would read as a
    /// trackpad delivering nothing.
    public let trackpad: TrackpadNumber

    /// Physical dimensions: the only way to turn a normalised position into a real distance.
    public let size: Size

    /// Carried by the event: a clock read when the frame is handled would measure when we woke up.
    public let time: TimeInterval

    /// In number order. `allTouches()` returns a set whose order varies between identical frames,
    /// which anything comparing one frame to the last would read as a change.
    public let contacts: [Contact]

    public init(trackpad: TrackpadNumber, size: Size, time: TimeInterval, contacts: [Contact]) {
        self.trackpad = trackpad
        self.size = size
        self.time = time
        self.contacts = contacts
    }
}
