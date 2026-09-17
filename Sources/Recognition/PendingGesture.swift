/// The gesture being counted and the instant it fires: what it would settle as if nothing more
/// arrived, so `3F×2` means two taps happened, never that a third is expected.
public struct PendingGesture: Equatable, Sendable {
    public let gesture: Gesture
    /// A tap from another trackpad fires this count and starts its own.
    public let trackpad: TrackpadNumber
    public let fires: Instant

    /// The whole of the multi-tap rule: same finger count, same trackpad, lifted before the
    /// deadline.
    func joins(_ tap: Stroke, lifted: Instant) -> Bool {
        gesture.fingers == tap.fingers && trackpad == tap.trackpad && lifted <= fires
    }
}
