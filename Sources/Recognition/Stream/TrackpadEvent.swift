/// One thing the trackpad stream said. Every way the stream changes what the engine believes is a
/// case here, so no caller can forget a route. Not `Sendable`: a touch's identity is the stream's
/// own object.
public enum TrackpadEvent: Equatable {
    /// Every touch on one trackpad, and the ones that just left. One left out has lifted.
    case touches([Touch])

    case pressed(Press)

    case released

    /// Which one is not known: the others report at once, so the one silent for a dropout
    /// interval left.
    case disconnected

    /// macOS switched the tap off and on. A lift during the gap was never reported, so every
    /// touch's identity is dropped; trackpads stand.
    case gap

    /// No report will name any touch or trackpad again.
    case stopped
}
