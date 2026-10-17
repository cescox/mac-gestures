/// The trackpad's button going down, as the stream reported it. The engine reads only that it
/// happened; the rest is kept for recordings, where Tap to Click's press might differ from a
/// hand's. A press does not say which device made it, so a mouse's is one too.
public struct Press: Equatable, Sendable {
    /// 0 is the left.
    public let button: Int
    /// Presses in a row, as the system counts them.
    public let clicks: Int
    public let flags: UInt64

    // The rest are nil in a recording made before they were kept.
    public let pressure: Double?
    public let subtype: Int?
    /// Zero for the hardware.
    public let sourceProcess: Int?
    public let sourceState: Int?
    public let sourceUserData: Int?

    public init(
        button: Int, clicks: Int, flags: UInt64, pressure: Double? = nil, subtype: Int? = nil,
        sourceProcess: Int? = nil, sourceState: Int? = nil, sourceUserData: Int? = nil
    ) {
        self.button = button
        self.clicks = clicks
        self.flags = flags
        self.pressure = pressure
        self.subtype = subtype
        self.sourceProcess = sourceProcess
        self.sourceState = sourceState
        self.sourceUserData = sourceUserData
    }
}
