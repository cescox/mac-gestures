/// The stream's identity for a trackpad, numbered; never joinable to the registry's `Trackpad`. Its
/// own type so a touch number cannot equal a trackpad by accident.
public struct TrackpadNumber: Hashable, Sendable {
    public let value: Int

    public init(value: Int) { self.value = value }
}
