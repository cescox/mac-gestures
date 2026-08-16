import Foundation
import Frames

/// The five values that decide what a tap is. Travel and lift spread judge a cohort once it has
/// resolved; the tap window is enforced while contacts are down; the land window decides who is in
/// a cohort; the multi-tap interval decides when a gesture stops growing.
public struct Thresholds: Sendable {
    /// How long a cohort admits new contacts after the first lands. Too short and a late contact is
    /// left out, so the tap fires with a smaller finger count than the user made.
    public var landWindow: TimeInterval = 0.080

    /// How far apart a cohort's departures may be and still read as lifting together.
    public var liftWindow: TimeInterval = 0.080

    /// How long contacts may stay on the glass and still be a tap rather than a hold.
    public var tapWindow: TimeInterval = 0.400

    /// How far a contact may stray from where it landed.
    public var travelCap: Millimetres = 8

    /// How long a gesture waits for a further tap before it is emitted. The one threshold a user
    /// sets, as Tap speed: it belongs to the person rather than the hardware.
    public var multiTapInterval: TimeInterval = 0.275

    public init() {}
}
