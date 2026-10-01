/// One touch as the stream reports it, before anything has been decided about it. The phase is the
/// stream's own: collapsing began, moved and stationary into down is `Sampling`'s decision.
public struct Reading {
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
    public let position: Point
    public let phase: Phase
    public let size: Size

    public init(
        identity: AnyHashable, trackpad: AnyHashable, position: Point, phase: Phase, size: Size
    ) {
        self.identity = identity
        self.trackpad = trackpad
        self.position = position
        self.phase = phase
        self.size = size
    }
}
