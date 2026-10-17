/// One touch exactly as the stream reported it, Apple's `NSTouch` without AppKit, so a sensor
/// and a recording reach the engine the same way. The phase is the stream's own, so a replay can
/// decide differently what counts as down.
public struct Touch: Equatable {
    /// An option set because the stream's own is one, though a touch has one phase.
    public struct Phase: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }

        public static let began = Phase(rawValue: 1)
        public static let moved = Phase(rawValue: 2)
        public static let stationary = Phase(rawValue: 4)
        public static let ended = Phase(rawValue: 8)
        public static let cancelled = Phase(rawValue: 16)

        /// Everything still on the glass.
        public static let touching: Phase = [.began, .moved, .stationary]
    }

    public let identity: AnyHashable
    public let trackpad: AnyHashable
    /// Normalised: a share of each axis, not yet a distance.
    public let point: Point
    public let phase: Phase
    public let size: Size

    public init(
        identity: AnyHashable, trackpad: AnyHashable, point: Point, phase: Phase, size: Size
    ) {
        self.identity = identity
        self.trackpad = trackpad
        self.point = point
        self.phase = phase
        self.size = size
    }
}
