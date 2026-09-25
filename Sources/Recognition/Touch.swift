/// A contact's identity, across every contact it makes. A trackpad ends a touch and begins it again
/// while the finger never leaves the glass; this is the only thing that says both halves were one
/// finger.
public struct Touch: Hashable, Sendable {
    public let value: Int

    public init(value: Int) { self.value = value }
}
