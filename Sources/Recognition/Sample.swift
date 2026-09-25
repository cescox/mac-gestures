/// One touch as the stream reported it, and the size of the glass it was reported on. The engine's
/// input, so a recording replays as samples with no AppKit type in them. A report names every touch
/// on the glass, so one it leaves out has lifted.
public struct Sample: Sendable {
    /// Began, moved and stationary are all down.
    public enum Phase: Sendable {
        case down
        case lifted
    }

    public let touch: Touch
    public let trackpad: TrackpadNumber
    public let position: Position
    public let phase: Phase
    /// How big the trackpad is, so whoever holds the sample can tell where the edges of its glass
    /// are.
    public let size: Size

    public init(
        touch: Touch, trackpad: TrackpadNumber, position: Position, phase: Phase, size: Size
    ) {
        self.touch = touch
        self.trackpad = trackpad
        self.position = position
        self.phase = phase
        self.size = size
    }
}
