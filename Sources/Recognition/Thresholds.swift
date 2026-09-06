import Foundation

/// The values that decide what a tap is, every one of them set by a person on Tap Tuning. A number
/// nobody sets is the engine's own, and what the product offers belongs to the catalogue: neither
/// lives here. Replaced as a unit, never a field at a time. An interval is how far apart two events
/// may be and still be one; a cap is the most a property may be.
public struct Thresholds: Sendable, Equatable {
    /// How far apart two contacts may land, and lift, and still be one tap. "Three fingers at once"
    /// is not observable, since the trackpad ends and begins a touch while the finger stays; this
    /// is. Lower splits a tap that belonged together, higher merges taps that did not.
    public var togetherInterval: TimeInterval = 0.080

    /// How long a tap may last, first landing to last lift. Judged only at lift: a contact still
    /// down is left alone however long, since a resting hand is the situation this app exists for.
    /// Past it a contact can never be a tap, which is what lets the engine keep one the trackpad
    /// stopped reporting.
    public var durationCap: TimeInterval = 0.250

    /// How far a contact may stray from where it landed. Above the roll a hand makes as it lands,
    /// and well below a slide. Which way to be wrong is decided: set short it refuses a tap and the
    /// finger is still there to try again; set long it runs an action nobody asked for.
    public var travelCap: Millimetres = 3

    /// How long a gesture waits for a further tap before it fires. Low runs the single-tap action
    /// twice on a double tap, the wrong action; high costs latency on every action, since the
    /// interval is the latency.
    public var multiTapInterval: TimeInterval = 0.350

    public init() {}
}
