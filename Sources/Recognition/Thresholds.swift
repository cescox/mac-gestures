import Foundation

/// The limits recognition runs by, as a person set them on Tuning; a switch that is off is `nil`.
/// An *interval* is how far apart two events may be and still count as one thing.
public struct Thresholds: Sendable, Equatable {
    /// How far apart two contacts may land, and lift, and still be one stroke.
    public var togetherInterval: TimeInterval = 0.080

    /// First landing to last lift. Past it a contact can never tap, which lets the engine keep one
    /// the trackpad has stopped reporting.
    public var tapWindow: TimeInterval = 0.250

    /// How far fingers may move and still count as not having moved: inside it a tap, fingers
    /// past it together a swipe.
    public var drift: Millimetres = 3

    /// How long a gesture waits for a further tap, or nil with *Multiple taps* off.
    public var multiTapInterval: TimeInterval? = 0.350

    /// The border along the bottom and sides that no tap counts, or nil with *Ignore palm brushes*
    /// off.
    public var palmGuard: PalmGuard? = PalmGuard(width: 4)

    public init() {}
}
