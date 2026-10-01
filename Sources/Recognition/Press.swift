/// The trackpad's button going down, as the stream reported it, and when. It does not say which
/// device made it, so a mouse's is one too.
public struct Press: Equatable, Sendable {
    public let at: Instant
    /// 0 is the left.
    public let button: Int
    /// Presses in a row, as the system counts them.
    public let clicks: Int
    public let flags: UInt64

    public init(at: Instant, button: Int, clicks: Int, flags: UInt64) {
        self.at = at
        self.button = button
        self.clicks = clicks
        self.flags = flags
    }
}
