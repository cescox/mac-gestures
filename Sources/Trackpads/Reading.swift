import AppKit
import Recognition

/// One touch as the stream reports it, before anything has been decided about it. Public as the
/// seam anything watching the raw stream is written at. The phase is the stream's own, not
/// `Sample.Phase`: collapsing it is `Sampling`'s decision, and a watcher could never replay that
/// differently.
public struct Reading {
    public let identity: NSObject
    /// Nil when the touch reports no device. Not handed out: `trackpad` is what a numbering asks
    /// for, so the stand-in is chosen once rather than at each caller.
    let device: NSObject?
    public let position: Point
    public let phase: NSTouch.Phase
    public let size: Size

    /// The trackpad this touch is on, or one stand-in where it reported no device: a dropped touch
    /// reads downstream as a trackpad that delivers nothing. Answered here so the sensor and a
    /// recording number the same things.
    public var trackpad: NSObject { device ?? Self.unattributed }

    /// `nonisolated(unsafe)`: it is only a key, compared by `isEqual:` and hashed by address, with
    /// nothing on it to race over.
    private nonisolated(unsafe) static let unattributed = NSObject()

    public init(
        identity: NSObject, device: NSObject?, position: Point, phase: NSTouch.Phase, size: Size
    ) {
        self.identity = identity
        self.device = device
        self.position = position
        self.phase = phase
        self.size = size
    }
}
