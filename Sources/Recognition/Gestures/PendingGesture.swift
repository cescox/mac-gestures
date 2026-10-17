/// The gesture being counted and the instant it fires: what it would settle as if nothing more
/// arrived, so `3F×2` means two taps happened, never that a third is expected.
public struct PendingGesture: Equatable, Sendable {
    public let gesture: Gesture
    /// A tap from another trackpad fires this count and starts its own.
    public let trackpad: TrackpadNumber
    public let fires: Instant

    /// This count with that tap joined, or nil where it displaces it: the whole multi-tap rule.
    func joined(by tap: Stroke, lifted: Instant, firing deadline: Instant) -> PendingGesture? {
        guard case let .tap(count) = gesture.kind,
            gesture.fingers == tap.fingers, trackpad == tap.trackpad, lifted <= fires
        else { return nil }
        return PendingGesture(
            gesture: .tap(fingers: gesture.fingers, count: count + 1), trackpad: trackpad,
            fires: deadline
        )
    }
}
